/-
RLT-DSC-002 · V1 — Research Core registration encoding.

Model of `CWallet::SendRegistrationTx` (src/wallet.cpp:2351-2422 at baseline
a3eb106715638e316eb03af383dc27aad2e89536). Bytes are modelled as `Nat`; the
username is the byte sequence returned by `std::string` (so lengths are byte
counts). Correspondence between this model and the C++ is recorded in
RLT-DSC-002 §2 (source reading + compiled-extraction harness), and lies
outside what these theorems establish.
-/
namespace RltDsc.V1

/-- "CFA:" -/
def prefixA : List Nat := [67, 70, 65, 58]
/-- "CF" ++ ('1' + i) ++ ":"  (wallet.cpp: `prefix += (char)('1' + i)`) -/
def prefixI (i : Nat) : List Nat := [67, 70, 49 + i, 58]

/-- `while (vchData.size() < 20) vchData.push_back(0);` -/
def pad20 (l : List Nat) : List Nat := l ++ List.replicate (20 - l.length) 0

/-- `username.substr(i * 16, 16)` -/
def chunk (u : List Nat) (i : Nat) : List Nat := (u.drop (16 * i)).take 16

def nChunks (n : Nat) : Nat := (n + 15) / 16

/-- Payload list in output order; `none` models the "too long" rejection. -/
def encode (u : List Nat) : Option (List (List Nat)) :=
  if 64 < u.length then none
  else if u.length ≤ 16 then some [pad20 (prefixA ++ u)]
  else some ((List.range (nChunks u.length)).map (fun i => pad20 (prefixI i ++ chunk u i)))

/-- Registration output value in base units (wallet.cpp:2354). -/
def outputValue : Nat := 10000

/-- Reference decoder (RLT-DSC specification for Research Core): drop the
4-byte prefix, strip trailing NULs, concatenate in index order. -/
def stripZeros (l : List Nat) : List Nat := (l.reverse.dropWhile (· == 0)).reverse
def decode (ps : List (List Nat)) : List Nat := (ps.map (fun p => stripZeros (p.drop 4))).flatten

/-! ### Lemmas -/

theorem dropWhile_replicate_append (m : Nat) (x : List Nat) :
    (List.replicate m 0 ++ x).dropWhile (· == 0) = x.dropWhile (· == 0) := by
  induction m with
  | zero => rfl
  | succ k ih => simp [List.replicate_succ, List.dropWhile_cons, ih]

theorem stripZeros_pad (c : List Nat) (m : Nat) (h : ∀ b ∈ c, b ≠ 0) :
    stripZeros (c ++ List.replicate m 0) = c := by
  unfold stripZeros
  rw [List.reverse_append, List.reverse_replicate, dropWhile_replicate_append]
  cases hc : c.reverse with
  | nil =>
    simp at hc; subst hc; rfl
  | cons a t =>
    have ha : a ∈ c := by
      have : a ∈ c.reverse := by rw [hc]; exact List.mem_cons_self a t
      exact List.mem_reverse.mp this
    have hne : (a == 0) = false := by simpa using h a ha
    rw [List.dropWhile_cons, hne]
    have h2 : c = (a :: t).reverse := by rw [← hc, List.reverse_reverse]
    rw [h2]; simp

theorem length_pad20 (l : List Nat) (h : l.length ≤ 20) : (pad20 l).length = 20 := by
  simp [pad20]; omega

theorem drop4_pad20 (p c : List Nat) (hp : p.length = 4) :
    (pad20 (p ++ c)).drop 4 = c ++ List.replicate (20 - (4 + c.length)) 0 := by
  simp [pad20, List.drop_append_eq_append_drop, hp]

theorem chunk_length (u : List Nat) (i : Nat) : (chunk u i).length ≤ 16 := by
  simp [chunk]; omega

theorem flatten_chunks (k : Nat) : ∀ u : List Nat, u.length ≤ 16 * k →
    ((List.range k).map (fun i => chunk u i)).flatten = u := by
  induction k with
  | zero =>
    intro u h
    cases u with
    | nil => rfl
    | cons a t => simp at h
  | succ k ih =>
    intro u h
    rw [List.range_succ_eq_map]
    simp only [List.map_cons, List.map_map, List.flatten_cons]
    have hk : (List.map ((fun i => chunk u i) ∘ Nat.succ) (List.range k)) =
              (List.map (fun i => chunk (u.drop 16) i) (List.range k)) := by
      apply List.map_congr_left
      intro i _
      simp [chunk, List.drop_drop, Nat.mul_succ]
      congr 2; omega
    rw [hk, ih (u.drop 16) (by simp; omega)]
    simp [chunk, List.take_append_drop]

/-! ### Theorems -/

/-- (a) output count: 1 for ≤ 16 bytes, otherwise ⌈n/16⌉, and always 1–4. -/
theorem encode_count (u : List Nat) (h : u.length ≤ 64) :
    ∃ ps, encode u = some ps ∧
      ps.length = (if u.length ≤ 16 then 1 else nChunks u.length) ∧
      1 ≤ ps.length ∧ ps.length ≤ 4 := by
  unfold encode
  by_cases h16 : u.length ≤ 16
  · refine ⟨[pad20 (prefixA ++ u)], by simp [show ¬ 64 < u.length by omega, h16], ?_⟩
    simp [h16]
  · refine ⟨(List.range (nChunks u.length)).map (fun i => pad20 (prefixI i ++ chunk u i)),
      by simp [show ¬ 64 < u.length by omega, h16], ?_⟩
    simp [h16, nChunks]; omega

/-- (a') rejection above 64 bytes. -/
theorem encode_reject (u : List Nat) (h : 64 < u.length) : encode u = none := by
  simp [encode, h]

/-- (b) every payload is exactly 20 bytes. -/
theorem encode_payload_length (u : List Nat) (ps : List (List Nat))
    (he : encode u = some ps) : ∀ p ∈ ps, p.length = 20 := by
  unfold encode at he
  split at he
  · cases he
  · split at he
    · rename_i h16; cases he; intro p hp; simp at hp; subst hp
      apply length_pad20; simp [prefixA]; omega
    · cases he; intro p hp; simp at hp
      obtain ⟨i, _, rfl⟩ := hp
      apply length_pad20; have := chunk_length u i; simp [prefixI]; omega

/-- (c) total value placed in registration outputs. -/
theorem encode_burn (u : List Nat) (ps : List (List Nat)) (_he : encode u = some ps) :
    ps.length * outputValue = 10000 * ps.length := by
  simp [outputValue, Nat.mul_comm]

/-- (d) round trip: decoding recovers every NUL-free username of ≤ 64 bytes. -/
theorem decode_encode (u : List Nat) (hlen : u.length ≤ 64) (hnz : ∀ b ∈ u, b ≠ 0) :
    (encode u).map decode = some u := by
  unfold encode
  by_cases h16 : u.length ≤ 16
  · simp [show ¬ 64 < u.length by omega, h16, decode]
    rw [drop4_pad20 _ _ (by rfl), stripZeros_pad _ _ hnz]
  · simp [show ¬ 64 < u.length by omega, h16, decode, List.map_map]
    have hk : ((List.range (nChunks u.length)).map
        ((fun p => stripZeros (p.drop 4)) ∘ fun i => pad20 (prefixI i ++ chunk u i))) =
        (List.range (nChunks u.length)).map (fun i => chunk u i) := by
      apply List.map_congr_left
      intro i _
      simp only [Function.comp]
      rw [drop4_pad20 _ _ (by rfl), stripZeros_pad]
      intro b hb
      exact hnz b (List.mem_of_mem_drop (List.mem_of_mem_take hb))
    rw [hk]
    exact flatten_chunks _ u (by simp [nChunks]; omega)

/-- (d') injectivity on the admissible domain. -/
theorem encode_injective (u v : List Nat)
    (hu : u.length ≤ 64) (hv : v.length ≤ 64)
    (hu0 : ∀ b ∈ u, b ≠ 0) (hv0 : ∀ b ∈ v, b ≠ 0)
    (h : encode u = encode v) : u = v := by
  have a := decode_encode u hu hu0
  have b := decode_encode v hv hv0
  rw [h] at a; rw [a] at b; exact Option.some.inj b

/-- (e) the third payload byte records the chunk index, so the order of
outputs in the transaction (change is inserted at a random position,
wallet.cpp:1400) can be recovered: distinct indices give distinct markers. -/
theorem marker_index (i : Nat) (c : List Nat) :
    (pad20 (prefixI i ++ c)).get? 2 = some (49 + i) := by
  simp [pad20, prefixI]

theorem marker_distinct (i j : Nat) (h : 49 + i = 49 + j) : i = j := by omega

/-- The single-output marker 'A' (65) differs from every multi-output index
'1'..'4' (49..52). -/
theorem marker_A_distinct (i : Nat) (hi : i < 4) : 65 ≠ 49 + i := by omega

/-- Boundary: exactly 16 bytes use the single "CFA:" form, 17 bytes use two outputs. -/
example : nChunks 17 = 2 ∧ nChunks 64 = 4 ∧ nChunks 49 = 4 ∧ nChunks 48 = 3 := by decide

end RltDsc.V1
