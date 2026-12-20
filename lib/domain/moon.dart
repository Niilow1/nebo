import 'dart:math';

import 'weather.dart';

const rad = pi / 180;
double epoch(DateTime d) => d.millisecondsSinceEpoch / 86400000 - 10957.5;
// Low-order lunar orbit with dominant solar perturbations (degrees).
(double, double) orbit(double t) {
  final l = 218.316 + 13.176396 * t,
      m = (134.963 + 13.064993 * t) * rad,
      f = (93.272 + 13.22935 * t) * rad,
      d = (297.85 + 12.190749 * t) * rad;
  return (
    (l +
            6.289 * sin(m) +
            1.274 * sin(2 * d - m) +
            .658 * sin(2 * d) +
            .214 * sin(2 * m) -
            .186 * sin((357.53 + .9856 * t) * rad) -
            .114 * sin(2 * f)) *
        rad,
    (5.128 * sin(f) +
            .28 * sin(m + f) +
            .277 * sin(m - f) +
            .173 * sin(2 * d - f)) *
        rad,
  );
}

double phase(DateTime date) {
  final t = epoch(date), g = (357.529 + .98560028 * t) * rad;
  return ((orbit(t).$1 / rad -
              280.459 -
              .98564736 * t -
              1.915 * sin(g) -
              .02 * sin(2 * g)) %
          360) /
      360;
}

(String, String) moonTimes(DateTime midnight, City city) {
  double altitude(int minute) {
    final t = epoch(midnight) + minute / 1440;
    final (l, b) = orbit(t);
    final e = 23.439 * rad, p = city.lat * rad;
    final ra = atan2(sin(l) * cos(e) - tan(b) * sin(e), cos(l)),
        dec = asin(sin(b) * cos(e) + cos(b) * sin(e) * sin(l));
    final h = (280.46061837 + 360.98564736629 * t + city.lon) * rad - ra;
    return sin(p) * sin(dec) + cos(p) * cos(dec) * cos(h) - .0023;
  }

  var rise = '—', set = '—';
  var prev = altitude(0);
  for (int i = 10; i <= 1440; i += 10) {
    final a = altitude(i);
    if ((a >= 0) != (prev >= 0)) {
      final n = (i - 10 * a / (a - prev)).round().clamp(0, 1439);
      final s =
          '${(n ~/ 60).toString().padLeft(2, "0")}:${(n % 60).toString().padLeft(2, "0")}';
      if (a >= 0) {
        rise = s;
      } else {
        set = s;
      }
    }
    prev = a;
  }
  return (rise, set);
}
