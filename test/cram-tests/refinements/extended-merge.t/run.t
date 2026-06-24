TODO: Currently the protocol cannot be merged for C.
  $ nuscr project Merge.nuscr C@Merge
  choice at B {
    (silent) y(int);
    Two() from B;
    (end)
  } or {
    (silent) x(int);
    One() from B;
    (end)
  } or {
    (silent) z(int);
    Three() from B;
    (end)
  }
