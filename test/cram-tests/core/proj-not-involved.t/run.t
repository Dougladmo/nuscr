Since B is not involved in the loop, the protocol should be projectable.

  $ nuscr project Loop.nuscr A@Example
  Foo() to B;
  rec Loop {
    choice at A {
      Bar() to C;
      continue Loop;
    } or {
      Baz() to C;
      continue Loop;
    } or {
      Qux() to C;
      (end)
    }
  }

  $ nuscr project Loop.nuscr B@Example
  Foo() from A;
  (end)

  $ nuscr project Loop.nuscr C@Example
  rec Loop {
    choice at A {
      Bar() from A;
      continue Loop;
    } or {
      Baz() from A;
      continue Loop;
    } or {
      Qux() from A;
      (end)
    }
  }

