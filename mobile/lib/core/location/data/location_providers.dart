import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:smart_dispatch_mobile/core/location/data/data_sources/geolocator_location_data_source.dart';
import 'package:smart_dispatch_mobile/core/location/data/repositories/location_repository_impl.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_repository.dart';

part 'generated/location_providers.g.dart';

@Riverpod(keepAlive: true)
GeolocatorLocationDataSource geolocatorLocationDataSource(Ref ref) =>
    const GeolocatorLocationDataSource();

@Riverpod(keepAlive: true)
LocationRepository locationRepository(Ref ref) =>
    LocationRepositoryImpl(ref.watch(geolocatorLocationDataSourceProvider));
