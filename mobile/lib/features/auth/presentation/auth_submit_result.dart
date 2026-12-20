/// Outcome of a sign-in or sign-up submission.
enum AuthSubmitResult {
  /// A supported user is signed in, so form secrets may be cleared.
  signedIn,

  /// The account is valid but its role cannot use this app.
  unsupportedRole,

  /// The request failed and retry state should be kept.
  failed,
}
