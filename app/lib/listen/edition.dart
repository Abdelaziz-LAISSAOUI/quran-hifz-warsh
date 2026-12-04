// Two editions of the app, from one code base (Android product flavors):
//   full: with Shaykh Yassin Al-Jazairi's recitation inside (~540 MB)
//   lite: without it, for phones short on space (~140 MB)
// Only the full edition bundles assets/audio; the lite one shows no
// listening at all.

import 'package:flutter/services.dart' show appFlavor;

/// Whether the reciter can be heard (false in the lite edition).
const bool canListen = appFlavor != 'lite';
