// A small child process for P02. It writes only synthetic lab data.
import 'dart:io';

const exitCodeValue = 7;
const cpuSeconds = 0.75;

final labRoot = File.fromUri(Platform.script).parent.parent;
final outputFile = File('${labRoot.path}/output/child-result.txt');

/// Uses the CPU for a short, fixed time; the count is only a visible result.
int boundedCpuWork(double seconds) {
  final watch = Stopwatch()..start();
  final limit = (seconds * 1000000).round();
  var count = 0;
  while (watch.elapsedMicroseconds < limit) {
    count++;
  }
  return count;
}

void main() {
  // Dart has no getppid(); the parent passes its own PID in an environment
  // variable. The real PPID is checked from outside (evidence/).
  final parentPid = Platform.environment['P02_PARENT_PID'] ?? 'unknown';

  print('CHILD: started');
  print('CHILD: PID=$pid (parent says its PID is $parentPid)');
  print(
    'CHILD: os=${Platform.operatingSystem} Dart=${Platform.version.split(' ').first}',
  );
  print('CHILD: CPU phase for $cpuSeconds seconds...');
  final iterations = boundedCpuWork(cpuSeconds);
  print('CHILD: CPU phase complete ($iterations loop iterations).');

  stdout.write(
    'CHILD: press Enter to continue and write synthetic lab output: ',
  );
  final line = stdin.readLineSync();
  if (line == null) {
    stderr.writeln(
      'CHILD: no terminal input was available. Run in a terminal and press '
      'Enter; no new output was written.',
    );
    exit(1);
  }

  outputFile.parent.createSync(recursive: true);
  outputFile.writeAsStringSync(
    'P02 synthetic lab output\n'
    'child_pid=$pid\n'
    'parent_pid=$parentPid\n'
    'os=${Platform.operatingSystem}\n'
    'cpu_iterations=$iterations\n'
    'requested_exit_code=$exitCodeValue\n',
    flush: true,
  );
  print('CHILD: wrote synthetic data to output/child-result.txt');
  print('CHILD: exiting with code $exitCodeValue.');
  exit(exitCodeValue);
}
