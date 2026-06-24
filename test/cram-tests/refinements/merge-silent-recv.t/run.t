C gets confused by the Confuse protocol, since they cannot determine whether A
takes Foo branch or Bar branch.

  $ nuscr project Confuse.nuscr C@Confuse
  project: User error: Unable to merge: (silent) x(int); One(xx: int) from A;
           (end) and (silent) y(int); One(xx: int) from A; (end) when
           projecting on role C
  [124]

  $ nuscr project AlsoConfuse.nuscr C@Confuse
  project: User error: Unable to merge: (silent) x(int); (silent) xxx(int);
           One(xx: int) from A; (end) and (silent) y(int); One(xx: int) from A;
           (end) when projecting on role C
  [124]

C cannot receive from either A or B, so they get very confused.

  $ nuscr project VeryConfuse.nuscr C@Confuse
  project: User error: Unable to merge: (silent) x(int); (silent) xxx(int);
           One(xx: int) from B; (end) and (silent) y(int); One(xx: int) from A;
           (end) when projecting on role C
  [124]

C doesn't get confused when they can be made aware of A's choice (directly).

  $ nuscr project Clear.nuscr C@Clear
  choice at A {
    (silent) x(int);
    (silent) xxx(int);
    One(xx: int) from A;
    (end)
  } or {
    (silent) y(int);
    Two(yy: int) from A;
    (end)
  }


C doesn't get confused when they can be made aware of A's choice (indirectly).

  $ nuscr project Clear.nuscr C@Clear
  choice at A {
    (silent) x(int);
    (silent) xxx(int);
    One(xx: int) from A;
    (end)
  } or {
    (silent) y(int);
    Two(yy: int) from A;
    (end)
  }

