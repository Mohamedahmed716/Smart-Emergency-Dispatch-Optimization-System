import 'dart:async';

import 'package:smart_dispatch_mobile/core/realtime/realtime_client.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_event.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/dtos/incident_dto.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident.dart';

/// Turns citizen `incident:status_updated` events into incidents.
///
/// Malformed payloads are forwarded as stream errors so callers can refetch
/// over REST; the subscription itself stays alive.
final class IncidentRealtimeDataSource {
  const IncidentRealtimeDataSource(this._client);

  final RealtimeClient _client;

  static const String statusUpdatedEvent = 'incident:status_updated';

  Stream<Incident> statusUpdates(String destination) {
    late StreamController<Incident> controller;
    StreamSubscription<RealtimeEvent>? subscription;
    controller = StreamController<Incident>(
      onListen: () {
        subscription = _client
            .subscribe(destination)
            .listen(
              (event) {
                if (event.name != statusUpdatedEvent) return;
                try {
                  controller.add(IncidentDto.fromJson(event.data).toEntity());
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
