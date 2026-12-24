import 'dart:async';

import 'package:smart_dispatch_mobile/core/realtime/realtime_client.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_event.dart';
import 'package:smart_dispatch_mobile/features/operator/data/dtos/assignment_dto.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment.dart';

/// Turns operator `assignment:created` events into assignments.
///
/// Malformed payloads are forwarded as stream errors so callers can
/// refetch over REST; the subscription itself stays alive.
final class AssignmentRealtimeDataSource {
  const AssignmentRealtimeDataSource(this._client);

  final RealtimeClient _client;

  static const String createdEvent = 'assignment:created';

  Stream<Assignment> assignmentsCreated(String destination) {
    late StreamController<Assignment> controller;
    StreamSubscription<RealtimeEvent>? subscription;
    controller = StreamController<Assignment>(
      onListen: () {
        subscription = _client
            .subscribe(destination)
            .listen(
              (event) {
                if (event.name != createdEvent) return;
                try {
                  controller.add(AssignmentDto.fromJson(event.data).toEntity());
                } catch (error, stackTrace) {
                  if (!controller.isClosed) {
                    controller.addError(error, stackTrace);
                  }
                }
              },
              onError: (Object error, StackTrace stackTrace) {
                if (!controller.isClosed) {
                  controller.addError(error, stackTrace);
                }
              },
            );
      },
      onCancel: () async {
        await subscription?.cancel();
        subscription = null;
      },
    );
    return controller.stream;
  }
}
