# Strong-cluster fixtures

- `band.png` and `capsules.png` are 1280 x 380 renders of a hex dump with one selected run of five
  bytes and its text column. `band.png` draws each selection as one continuous band; `capsules.png`
  draws every selected byte as its own rounded capsule. Everything else in the two images is
  identical (`band.png` is `capsules.png` with the two selection regions replaced by the band
  rendering), so the only differences are the gaps and corners between bytes: 0.18% of pixels and
  8% of the densest 32 px patch, which the whole-image and patch rules accept, but 22 separate
  clusters of strong differences.
- `noise-actual.png` and `noise-expected.png` are a text-rendering pair (max channel delta 23) with no
  strong difference at all.
