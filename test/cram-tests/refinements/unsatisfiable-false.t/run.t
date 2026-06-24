Nuscr should not report an error if ValidateRefinementSatisfiability is not
enabled.
  $ nuscr project UnsatisfiableDisabled.nuscr A@Unsat
  Hello(x: (x:int{false})) to B;
  (end)

Nuscr should report an error if ValidateRefinementSatisfiability is enabled.
  $ nuscr project Unsatisfiable.nuscr A@Unsat
  project: User error: Refinements cannot be satisfied
  [124]
