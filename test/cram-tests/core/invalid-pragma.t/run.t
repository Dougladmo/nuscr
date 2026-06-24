An invalid pragma should raise a user error.
(Not an internal error).

  $ nuscr project Invalid.nuscr A@Hello
  project: User error: Unknown pragma: ThisPragmaShouldNotExist
  [124]
