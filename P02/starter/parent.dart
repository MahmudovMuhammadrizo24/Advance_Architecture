// Starts, observes and waits for the P02 child process using dart:io.
import 'dart:async';
import 'dart:io';

Future<void> main() async {
  final childPath = File.fromUri(Platform.script.resolve('child.dart')).path;
  final dart = Platform.resolvedExecutable;
  print('PARENT: PID=$pid, starting child with this Dart runtime: $dart');

  // inheritStdio: the child uses this terminal for input and output.
  // On Windows Process.start calls CreateProcessW; on Linux/macOS it forks
  // (or spawns) and then execs. Dart does not expose fork() itself.
  final child = await Process.start(
    dart,
    [childPath],
    mode: ProcessStartMode.inheritStdio,
    environment: {'P02_PARENT_PID': '$pid'},
  );
  print('PARENT: child PID is ${child.pid}; waiting for it to exit.');

  // Ctrl+C: end only the one child this lab owns, never other processes.
  var interrupted = false;
  final sigint = ProcessSignal.sigint.watch().listen((_) {
    interrupted = true;
    print('\nPARENT: Ctrl+C received. Ending only this lab child process.');
    child.kill();
  });

  final exitCodeValue = await child.exitCode; // waits, then collects the code
  await sigint.cancel();

  if (interrupted) {
    print('PARENT: child ended after interruption with code $exitCodeValue.');
    exit(0);
  }

  print('PARENT: exitCode completed; child exit code was $exitCodeValue.');
  if (exitCodeValue == 7) {
    print(
      'PARENT: non-zero is intentional in this lab; '
      'the parent reports it and exits normally.',
    );
  } else if (exitCodeValue != 0) {
    print(
      'PARENT: unexpected child result; read the child\'s error above '
      'and check the lab guide.',
    );
    exit(1);
  }
}
