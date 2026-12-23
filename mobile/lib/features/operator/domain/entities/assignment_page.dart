import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment.dart';

/// One page of the signed-in operator's assignments, newest first.
final class AssignmentPage {
  const AssignmentPage({
    required this.items,
    required this.page,
    required this.limit,
    required this.total,
  });

  final List<Assignment> items;
  final int page;
  final int limit;
  final int total;
}
