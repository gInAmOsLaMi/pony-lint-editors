primitive One
primitive Two
type Reason is (One | Two)

primitive IRCClientErrorString
  """
  Returns an error description.
  """

  fun apply(reason: Reason): String =>
    match \exhaustive\ reason
    | One => "first"
    | Two => "second"
    end
