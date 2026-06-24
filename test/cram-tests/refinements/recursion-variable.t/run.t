The protocol with recursion variable should be well-formed.
  $ nuscr project Recursion.nuscr A@Recursion1 --show-solver-queries
  rec X [count<A>: int = 0] {
    Num(curr: (curr:int{curr = count})) to B;
    continue X [count + 1];
  }





  $ nuscr project Recursion.nuscr A@Recursion2 --show-solver-queries
  (declare-const count Int)
  (declare-const freshvar$0 Int)
  (assert (not (>= count 0)))
  (assert (= freshvar$0 0))
  (assert (= freshvar$0 count))
  (check-sat)
  
  (declare-const count Int)
  (declare-const curr Int)
  (declare-const freshvar$1 Int)
  (assert (not (>= count 0)))
  (assert (= freshvar$1 (+ count 1)))
  (assert (= freshvar$1 count))
  (assert (= curr count))
  (assert (>= count 0))
  (check-sat)
  
  rec X [count<A>: (count:int{count >= 0}) = 0] {
    Num(curr: (curr:int{curr = count})) to B;
    continue X [count + 1];
  }



When projected on B, the recursion variable `count` should not appear.

  $ nuscr project Recursion.nuscr B@Recursion1
  rec X [(silent) count<A>: int = 0] {
    Num(curr: (curr:int{curr = count})) from A;
    continue X;
  }

  $ nuscr project Recursion.nuscr B@Recursion2
  rec X [(silent) count<A>: (count:int{count >= 0}) = 0] {
    Num(curr: (curr:int{curr = count})) from A;
    continue X;
  }
