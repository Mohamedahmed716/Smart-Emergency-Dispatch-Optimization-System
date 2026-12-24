/// Incident severity level from 1 (lowest) to 5 (most urgent).
final class Severity {
  factory Severity(int value) =>
      tryParse(value) ??
      (throw FormatException('Severity out of range: $value'));

  const Severity._(this.value);

  final int value;

  static Severity? tryParse(int value) =>
      value >= 1 && value <= 5 ? Severity._(value) : null;

  @override
  bool operator ==(Object other) => other is Severity && other.value == value;

  @override
  int get hashCode => value.hashCode;
}
