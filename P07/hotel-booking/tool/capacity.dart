// The L04 capacity estimate, printed line by line. Run:
//   dart run tool/capacity.dart
// docs/capacity.md writes the same numbers as tables.

// Assumptions: our guesses, written down so anyone can check them and change
// them.
const visitorsPerDay = 1440; // people who open the hotel's booking page
const searchesPerVisitor = 20; // each one tries several dates
const bookingsPerDay = 20; // 40 rooms, most stays are two nights
const peakFactor = 10; // the busiest minutes compared with the average
const rooms = 40; // one availability query per room per search
const rowBytes = 600; // one reservation row plus its index
const answerKb = 2; // one search answer as JSON
const photosKb = 2000; // ten room photos of 200 KB on the booking page
const secondsPerDay = 86400;

void main() {
  final searchesPerDay = visitorsPerDay * searchesPerVisitor;
  final average = searchesPerDay / secondsPerDay;
  final peak = average * peakFactor;
  final peakPerMinute = searchesPerDay * peakFactor ~/ 1440;
  final bookingsAtPeak = bookingsPerDay / secondsPerDay * peakFactor;
  final visitorsAtPeak = visitorsPerDay / secondsPerDay * peakFactor;
  final storageMb = bookingsPerDay * 365 * rowBytes / 1000000;

  print(
    'Searches per day: $visitorsPerDay visitors x $searchesPerVisitor '
    '= $searchesPerDay',
  );
  print(
    'Searches per second: average ${average.toStringAsFixed(2)}, '
    'peak ${peak.toStringAsFixed(2)} ($peakPerMinute per minute)',
  );
  print(
    'Bookings: $bookingsPerDay per day, '
    '${bookingsAtPeak.toStringAsFixed(4)} per second at peak, '
    '${searchesPerDay ~/ bookingsPerDay} searches per booking',
  );
  print(
    'Database queries at peak: ${peak.toStringAsFixed(2)} searches/s x '
    '$rooms rooms = ${(peak * rooms).toStringAsFixed(2)} per second',
  );
  print(
    'Reservation storage: $bookingsPerDay x 365 x $rowBytes bytes = '
    '${storageMb.toStringAsFixed(2)} MB per year',
  );
  print(
    'Bandwidth at peak: search answers '
    '${(peak * answerKb).toStringAsFixed(2)} KB/s, '
    'room photos ${(visitorsAtPeak * photosKb).toStringAsFixed(2)} KB/s',
  );
}
