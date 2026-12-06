class ApiFailure implements Exception {
  const ApiFailure(this.code, {this.status, this.networkUnavailable = false});
  final String code;
  final int? status;
  final bool networkUnavailable;
}
