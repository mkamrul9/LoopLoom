import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'app.dart';
import 'browser_location_stub.dart'
    if (dart.library.js_interop) 'browser_location_web.dart'
    as browser_location;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'potion-base-2M (in-app coach)',
    ], await rootBundle.loadString('assets/coach/LICENSE.txt'));
    yield LicenseEntryWithLineBreaks([
      'Roboto and Roboto Mono (a few symbols added)',
    ], await rootBundle.loadString('assets/fonts/LICENSE.txt'));
  });
  usePathUrlStrategy();
  runApp(ReasonmintApp(initialLocation: browser_location.currentLocation()));
}
