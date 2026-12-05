// Android keeps screen sharing alive with a foreground service. The package that does that has no web version,
// so the web build gets an empty stand-in and never loads it.
export 'package:garbigo_frontend/features/calls/share_service_stub.dart' if (dart.library.io) 'package:garbigo_frontend/features/calls/share_service_io.dart';
