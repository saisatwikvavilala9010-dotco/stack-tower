import 'package:flutter_test/flutter_test.dart';
import 'package:stack_tower/net/online_monitor.dart';

OnlineMonitor monitorWith(List<bool> results, {int failures = 2}) {
  final queue = List<bool>.from(results);
  return OnlineMonitor(
    failuresToGoOffline: failures,
    probe: () async => queue.isEmpty ? false : queue.removeAt(0),
  );
}

void main() {
  test('success keeps it online', () async {
    final m = monitorWith([true]);
    expect(await m.check(), true);
    expect(m.online.value, true);
  });

  test('one failed background check does not go offline', () async {
    final m = monitorWith([false]);
    expect(await m.check(), true);
    expect(m.online.value, true);
  });

  test('two consecutive failures go offline', () async {
    final m = monitorWith([false, false]);
    await m.check();
    expect(await m.check(), false);
    expect(m.online.value, false);
  });

  test('immediate failure goes offline at once', () async {
    final m = monitorWith([false]);
    expect(await m.check(immediate: true), false);
    expect(m.online.value, false);
  });

  test('recovers after a success', () async {
    final m = monitorWith([false, true]);
    await m.check(immediate: true);
    expect(m.online.value, false);
    expect(await m.check(), true);
    expect(m.online.value, true);
  });

  test('a success resets the failure streak', () async {
    final m = monitorWith([false, true, false]);
    await m.check();
    await m.check();
    await m.check();
    expect(m.online.value, true); // fail, ok, fail -> never 2 in a row
  });

  test('a throwing probe counts as a failure, not a crash', () async {
    final m = OnlineMonitor(probe: () async => throw Exception('boom'));
    expect(await m.check(immediate: true), false);
  });
}
