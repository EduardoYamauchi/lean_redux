import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import "package:lean_redux/lean_redux.dart";
import 'package:lean_redux/testing.dart';

void main() {
  //
  // These tests should probably use a mocked time, but they use the real one.
  // For this reason it may be necessary to use a multiplier (4 in this case
  // to account for timing errors.
  Duration duration(int value) => Duration(milliseconds: value * 4);

  late MyPersistor persistor;
  late LocalDb localDb;

  Future<void> setupPersistorAndLocalDb({
    Duration? throttle,
    Duration? saveDuration,
  }) async {
    persistor = MyPersistor(throttle: throttle, saveDuration: saveDuration);
    await persistor.init();
    await persistor.deleteState();
    localDb = persistor.localDb;
  }

  Future<StoreTester<AppState>> createStoreTester() async {
    //
    var initialState = await persistor.readState();

    if (initialState == null) {
      initialState = AppState.initialState();
      await persistor.saveInitialState(initialState);
    }

    var store = Store<AppState>(
      initialState: initialState,
      persistor: persistor,
    );

    return StoreTester.from(store);
  }

  /// Waits until the db holds [name]. The tests below that use a throttle run
  /// on the real clock, because the persistor reads `DateTime.now()`, and CI
  /// machines can run timers late. So they wait for a result, with a generous
  /// deadline, instead of sampling it at fixed moments.
  Future<void> waitUntilDbIs(String name) async {
    final deadline = DateTime.now().add(const Duration(seconds: 30));
    while (localDb.get(db: "main", id: Id("name")) != name) {
      if (DateTime.now().isAfter(deadline)) {
        fail("The db never got $name. Persists: ${persistor.persists}");
      }
      await Future.delayed(const Duration(milliseconds: 10));
    }
  }

  void printResults(List<Object> results) =>
      print("-\nRESULTS:\n${results.join("\n")}\n-");

  test('Create some simple state and persist, without throttle.', () async {
    //
    await setupPersistorAndLocalDb();

    var storeTester = await createStoreTester();
    expect(storeTester.state.name, "John");
    expect(
      await storeTester.store.readStateFromPersistence(),
      storeTester.state,
    );

    storeTester.dispatch(ChangeNameAction("Mary"));
    TestInfo<AppState> info1 = await (storeTester.waitAllGetLast([
      ChangeNameAction,
    ]));
    expect(localDb.get(db: "main", id: Id("name")), "Mary");
    expect(await storeTester.store.readStateFromPersistence(), info1.state);

    storeTester.dispatch(ChangeNameAction("Steve"));
    TestInfo<AppState> info2 = await (storeTester.waitAllGetLast([
      ChangeNameAction,
    ]));
    expect(localDb.get(db: "main", id: Id("name")), "Steve");
    expect(await storeTester.store.readStateFromPersistence(), info2.state);
  });

  test('Create some simple state and persist, with a 5 second throttle. '
      'The throttle is long so that a slow machine still checks the db before '
      'it ends.', () async {
    //
    await setupPersistorAndLocalDb(throttle: const Duration(seconds: 5));

    var storeTester = await createStoreTester();
    expect(storeTester.state.name, "John");
    expect(
      await storeTester.store.readStateFromPersistence(),
      storeTester.state,
    );

    // 1) The state is changed, but the persisted AppState is not.
    storeTester.dispatch(ChangeNameAction("Mary"));
    TestInfo<AppState?> info1 = await (storeTester.waitAllGetLast([
      ChangeNameAction,
    ]));
    expect(localDb.get(db: "main", id: Id("name")), "John");
    expect(info1.state!.name, "Mary");
    expect(
      await storeTester.store.readStateFromPersistence(),
      isNot(info1.state),
    );

    // 2) The state is changed, but the persisted AppState is not.
    storeTester.dispatch(ChangeNameAction("Steve"));
    TestInfo<AppState?> info2 = await (storeTester.waitAllGetLast([
      ChangeNameAction,
    ]));
    expect(localDb.get(db: "main", id: Id("name")), "John");
    expect(info2.state!.name, "Steve");
    expect(
      await storeTester.store.readStateFromPersistence(),
      isNot(info2.state),
    );

    // 3) The state is changed, but the persisted AppState is not.
    storeTester.dispatch(ChangeNameAction("Eve"));
    TestInfo<AppState?> info3 = await (storeTester.waitAllGetLast([
      ChangeNameAction,
    ]));
    expect(localDb.get(db: "main", id: Id("name")), "John");
    expect(info3.state!.name, "Eve");
    expect(
      await storeTester.store.readStateFromPersistence(),
      isNot(info3.state),
    );

    // 4) Now lets wait until the save is done.
    await waitUntilDbIs("Eve");
    expect(
      await storeTester.store.readStateFromPersistence(),
      storeTester.state,
    );
  });

  test("There is no throttle. "
      "The state is changed each 40 milliseconds. "
      "Here we test that the initial state is persisted, "
      "and then that the state and the persistence change together.", () async {
    //
    List<String> results = [];

    await setupPersistorAndLocalDb(throttle: null);
    var storeTester = await createStoreTester();

    String result = writeStateAndDb(storeTester, localDb);
    results.add(result);

    int count = 0;
    Completer completer = Completer();

    Timer.periodic(duration(40), (timer) {
      storeTester.dispatch(ChangeNameAction(count.toString()));
      String result = writeStateAndDb(storeTester, localDb);
      results.add(result);
      count++;
      if (count == 8) {
        timer.cancel();
        completer.complete();
      }
    });

    await completer.future;

    printResults(results);

    expect(
      results.join(),
      "(state:John, db: John)"
      "(state:0, db: 0)"
      "(state:1, db: 1)"
      "(state:2, db: 2)"
      "(state:3, db: 3)"
      "(state:4, db: 4)"
      "(state:5, db: 5)"
      "(state:6, db: 6)"
      "(state:7, db: 7)",
    );
  });

  test("Pausing then resuming: "
      "There is no throttle. "
      "The state is changed each 40 milliseconds. "
      "We pause the persistor at the 3rd change, and resume it at the 6th. "
      "Here we test that the initial state is persisted, "
      "and then that the state and the persistence change together.", () async {
    //
    List<String> results = [];

    await setupPersistorAndLocalDb(throttle: null);
    var storeTester = await createStoreTester();

    String result = writeStateAndDb(storeTester, localDb);
    results.add(result);

    int count = 0;
    Completer completer = Completer();

    Timer.periodic(duration(40), (timer) {
      storeTester.dispatch(ChangeNameAction(count.toString()));
      String result = writeStateAndDb(storeTester, localDb);
      results.add(result);
      count++;
      if (count == 8) {
        timer.cancel();
        completer.complete();
      }

      if (count == 3) storeTester.store.pausePersistor();
      if (count == 6) storeTester.store.resumePersistor();
    });

    await completer.future;

    printResults(results);

    expect(
      results.join(),
      "(state:John, db: John)"
      "(state:0, db: 0)"
      "(state:1, db: 1)"
      "(state:2, db: 2)" // PAUSE here.
      "(state:3, db: 2)"
      "(state:4, db: 2)"
      "(state:5, db: 2)" // RESUME here.
      "(state:6, db: 6)"
      "(state:7, db: 7)",
    );
  });

  //

  test(
    "The throttle period is 215 milliseconds. "
    "The state is changed each 60 milliseconds (at 0, 60, 120, 180, 240 etc). "
    "Persistence starts at most once per throttle period, persists the states "
    "in order, never runs ahead of the state, and always persists the last "
    "state. The test uses the real clock, and CI machines can run timers "
    "late, so it checks these guarantees and not the exact moments.",
    () async {
      //
      final throttle = duration(215);
      await setupPersistorAndLocalDb(throttle: throttle);
      var storeTester = await createStoreTester();

      // It starts with state and db in the initial state.
      expect(writeStateAndDb(storeTester, localDb), "(state:John, db: John)");
      persistor.persists.clear();

      int count = 0;
      Completer completer = Completer();

      Timer.periodic(duration(60), (timer) {
        storeTester.dispatch(ChangeNameAction(count.toString()));

        // The db holds the initial state or a state that came before.
        final db = localDb.get(db: "main", id: Id("name")) as String?;
        if (db != "John") {
          expect(int.parse(db!), lessThanOrEqualTo(count));
        }

        count++;
        if (count == 15) {
          timer.cancel();
          completer.complete();
        }
      });

      await completer.future;

      // The last state reaches the db when the throttle period ends.
      await waitUntilDbIs("14");

      printResults(persistor.persists);

      final persists = persistor.persists;
      expect(persists.last.name, "14");

      // States are persisted in order, each one once.
      final names = [for (final persist in persists) int.parse(persist.name!)];
      for (var i = 1; i < names.length; i++) {
        expect(names[i], greaterThan(names[i - 1]));
      }

      // Persistence starts at most once per throttle period. The time is taken
      // when persistDifference starts, a few microseconds after the persistor
      // checks the throttle, hence the small tolerance.
      for (var i = 1; i < persists.length; i++) {
        expect(
          persists[i].time.difference(persists[i - 1].time),
          greaterThanOrEqualTo(throttle - const Duration(milliseconds: 20)),
          reason: "Persists started too close together: $persists",
        );
      }
    },
  );

  test("Pausing then resuming: "
      "The throttle period is 215 milliseconds. "
      "The state is changed each 60 milliseconds (at 0, 60, 120, 180, 240 etc). "
      "We pause the persistor at the 5th change, and resume it at the 12th. "
      "Here we test that the initial state is persisted, "
      "and then that the state and the persistence occur when they should.", () async {
    //
    List<String> results = [];

    await setupPersistorAndLocalDb(throttle: duration(215));
    var storeTester = await createStoreTester();

    String result = writeStateAndDb(storeTester, localDb);
    results.add(result);

    int count = 0;
    Completer completer = Completer();

    Timer.periodic(duration(60), (timer) {
      storeTester.dispatch(ChangeNameAction(count.toString()));
      String result = writeStateAndDb(storeTester, localDb);
      results.add(result);
      count++;
      if (count == 15) {
        timer.cancel();
        completer.complete();
      }

      if (count == 5) storeTester.store.pausePersistor();
      if (count == 12) storeTester.store.resumePersistor();
    });

    await completer.future;

    printResults(results);

    expect(
      results.join('\n'),
      "(state:John, db: John)\n" // It starts with state and db in the initial state: John.
      "(state:0, db: John)\n" // Changed state in 60 millis.
      "(state:1, db: John)\n" // Changed state in 120 millis.
      "(state:2, db: John)\n" // Changed state in 180 millis.
      "(state:3, db: 2)\n" // Changed state in 240 millis. Saved db em 215 millis.
      "(state:4, db: 4)\n" // Changed state in 300 millis. PERSIST AND PAUSE here.
      "(state:5, db: 4)\n" // Changed state in 360 millis.
      "(state:6, db: 4)\n" // Changed state in 420 millis.
      "(state:7, db: 4)\n" // Changed state in 480 millis. Saved db em 430 millis.
      "(state:8, db: 4)\n" // Changed state in 540 millis.
      "(state:9, db: 4)\n" // Changed state in 600 millis.
      "(state:10, db: 4)\n" // Changed state in 660 millis. Saved db em 645 millis.
      "(state:11, db: 4)\n" // Changed state in 720 millis. RESUME here.
      "(state:12, db: 11)\n" // Changed state in 780 millis.
      "(state:13, db: 11)\n" // Changed state in 840 millis.
      "(state:14, db: 11)\n",
    ); // Changed state in 900 millis. Saved db em 860 millis.
  }, skip: 'Requires precise timing');

  test("Persisting and pausing, then resuming: "
      "The throttle period is 215 milliseconds. "
      "The state is changed each 60 milliseconds (at 0, 60, 120, 180, 240 etc). "
      "We pause the persistor at the 5th change, and resume it at the 12th. "
      "Here we test that the initial state is persisted, "
      "and then that the state and the persistence occur when they should.", () async {
    //
    List<String> results = [];

    await setupPersistorAndLocalDb(throttle: duration(215));
    var storeTester = await createStoreTester();

    String result = writeStateAndDb(storeTester, localDb);
    results.add(result);

    int count = 0;
    Completer completer = Completer();

    Timer.periodic(duration(60), (timer) {
      storeTester.dispatch(ChangeNameAction(count.toString()));
      String result = writeStateAndDb(storeTester, localDb);
      results.add(result);
      count++;
      if (count == 15) {
        timer.cancel();
        completer.complete();
      }

      if (count == 5) storeTester.store.persistAndPausePersistor();
      if (count == 12) storeTester.store.resumePersistor();
    });

    await completer.future;

    printResults(results);

    // Expected: ... te:5, db: 2)(state:6 ...
    // Actual: ... te:5, db: 4)(state:6 ...

    expect(
      results.join('\n'),
      "(state:John, db: John)\n" // It starts with state and db in the initial state: John.
      "(state:0, db: John)\n" // Changed state in 60 millis.
      "(state:1, db: John)\n" // Changed state in 120 millis.
      "(state:2, db: John)\n" // Changed state in 180 millis.
      "(state:3, db: 2)\n" // Changed state in 240 millis. Saved db em 215 millis.
      "(state:4, db: 2)\n" // Changed state in 300 millis. PAUSE here.
      "(state:5, db: 2)\n" // Changed state in 360 millis.
      "(state:6, db: 2)\n" // Changed state in 420 millis.
      "(state:7, db: 2)\n" // Changed state in 480 millis. Saved db em 430 millis.
      "(state:8, db: 2)\n" // Changed state in 540 millis.
      "(state:9, db: 2)\n" // Changed state in 600 millis.
      "(state:10, db: 2)\n" // Changed state in 660 millis. Saved db em 645 millis.
      "(state:11, db: 2)\n" // Changed state in 720 millis. RESUME here.
      "(state:12, db: 11)\n" // Changed state in 780 millis.
      "(state:13, db: 11)\n" // Changed state in 840 millis.
      "(state:14, db: 11)\n",
    ); // Changed state in 900 millis. Saved db em 860 millis.
  }, skip: 'Requires precise timing');

  testWidgets("There is no throttle. "
      "Each save takes 430 milliseconds. "
      "The state is changed each 120 milliseconds. "
      "Here we test that the initial state is persisted, "
      "and then that the state and the persistence occur when they should. "
      "With no throttle the persistor never needs the clock, so this runs on "
      "fake time, and the timing is exact.", (tester) async {
    //
    List<String> results = [];

    await setupPersistorAndLocalDb(throttle: null, saveDuration: duration(430));

    // Saving the initial state takes 430 milliseconds of fake time.
    final created = createStoreTester();
    await tester.pump(duration(430));
    var storeTester = await created;

    String result = writeStateAndDb(storeTester, localDb);
    results.add(result);

    int count = 0;
    Completer completer = Completer();

    Timer.periodic(duration(120), (timer) {
      storeTester.dispatch(ChangeNameAction(count.toString()));

      String result = writeStateAndDb(storeTester, localDb);
      results.add(result);

      count++;
      if (count == 16) {
        timer.cancel();
        completer.complete();
      }
    });

    // Fake time: runs the 16 changes and the saves, in order.
    while (!completer.isCompleted) {
      await tester.pump(duration(120));
    }

    // Lets the saves still running finish, so no timer is left pending.
    await tester.pump(duration(430 * 3));

    printResults(results);

    expect(
      results.join(),
      "(state:John, db: John)" // It starts with state and db in the initial state: John.
      "(state:0, db: John)" // Changed the state in 120 millis. Started saving state 0 (will finish: 120+430=550 millis).
      "(state:1, db: John)" // Changed the state in 240 millis.
      "(state:2, db: John)" // Changed state in 360 millis.
      "(state:3, db: John)" // Changed state in 480 millis. Started saving state 3 in 275 millis (will finish: 550+430=980 millis).
      "(state:4, db: 0)" // Changed state in 600 millis.
      "(state:5, db: 0)" // Changed state in 720 millis.
      "(state:6, db: 0)" // Changed state in 840 millis.
      "(state:7, db: 0)" // Changed state in 960 millis. Started saving state 7 in 490 millis (will finish: 980+430=1410 millis).
      "(state:8, db: 3)" // Changed state in 1080 millis.
      "(state:9, db: 3)" // Changed state in 1200 millis.
      "(state:10, db: 3)" // Changed state in 1320 millis. Started saving state 10 in 705 millis (will finish: 1410+430=1840 millis).
      "(state:11, db: 7)" // Changed state in 1440 millis.
      "(state:12, db: 7)" // Changed state in 1560 millis.
      "(state:13, db: 7)" // Changed state in 1680 millis.
      "(state:14, db: 7)" // Changed state in 1800 millis.
      "(state:15, db: 10)",
    ); // Changed state in 1920 millis. Started saving state 15 in 920 millis (will finish: 1840+430 millis).
  });

  testWidgets("Pausing then resuming: "
      "There is no throttle. "
      "Each save takes 430 milliseconds. "
      "The state is changed each 120 milliseconds. "
      "We pause the persistor at 600 millis (state: 4), and resume it at 1440 millis (state: 11). "
      "Here we test that the initial state is persisted, "
      "and then that the state and the persistence occur when they should. "
      "With no throttle the persistor never needs the clock, so this runs on "
      "fake time, and the timing is exact.", (tester) async {
    //
    List<String> results = [];

    await setupPersistorAndLocalDb(throttle: null, saveDuration: duration(430));

    // Saving the initial state takes 430 milliseconds of fake time.
    final created = createStoreTester();
    await tester.pump(duration(430));
    var storeTester = await created;

    String result = writeStateAndDb(storeTester, localDb);
    results.add(result);

    int count = 0;
    Completer completer = Completer();

    Timer.periodic(duration(120), (timer) {
      storeTester.dispatch(ChangeNameAction(count.toString()));

      String result = writeStateAndDb(storeTester, localDb);
      results.add(result);

      count++;
      if (count == 16) {
        timer.cancel();
        completer.complete();
      }

      if (count == 5) storeTester.store.pausePersistor();
      if (count == 12) storeTester.store.resumePersistor();
    });

    // Fake time: runs the 16 changes and the saves, in order.
    while (!completer.isCompleted) {
      await tester.pump(duration(120));
    }

    // Lets the saves still running finish, so no timer is left pending.
    await tester.pump(duration(430 * 3));

    printResults(results);

    expect(
      results.join(),
      "(state:John, db: John)" // It starts with state and db in the initial state: John.
      "(state:0, db: John)" // Changed the state in 120 millis. Started saving state 0 (will finish: 120+430=550 millis).
      "(state:1, db: John)" // Changed the state in 240 millis.
      "(state:2, db: John)" // Changed state in 360 millis.
      "(state:3, db: John)" // Changed state in 480 millis. Started saving state 3 in 275 millis (will finish: 550+430=980 millis).
      "(state:4, db: 0)" // Changed state in 600 millis. PAUSED here.
      "(state:5, db: 0)" // Changed state in 720 millis.
      "(state:6, db: 0)" // Changed state in 840 millis.
      "(state:7, db: 0)" // Changed state in 960 millis. Does NOT save, because it's paused.
      "(state:8, db: 3)" // Changed state in 1080 millis. Changed to 3, because previous save finished.
      "(state:9, db: 3)" // Changed state in 1200 millis.
      "(state:10, db: 3)" // Changed state in 1320 millis. Started saving state 10 in 705 millis (will finish: 1410+430=1840 millis).
      "(state:11, db: 3)" // Changed state in 1440 millis. RESUMED here. Will start saving 11.
      "(state:12, db: 3)" // Changed state in 1560 millis.
      "(state:13, db: 3)" // Changed state in 1680 millis.
      "(state:14, db: 3)" // Changed state in 1800 millis.
      "(state:15, db: 11)",
    ); // Changed state in 1920 millis. Changed to 11, because previous save finished.
  });

  test(
    "There is a 300 millis throttle. "
    "A first state change happens. A save starts immediately. "
    "A second state change happens right after the first. "
    "No other state changes happen. "
    "A second save happens when the throttle period ends. "
    "This second save is necessary to save the second state change.",
    () async {
      //
      final throttle = duration(300);
      await setupPersistorAndLocalDb(throttle: throttle, saveDuration: null);

      var storeTester = await createStoreTester();

      /// Discard the time waiting for the saving of the initial state.
      await Future.delayed(throttle + duration(50));
      expect(writeStateAndDb(storeTester, localDb), "(state:John, db: John)");
      persistor.persists.clear();

      // The throttle period is over, so the state is saved right away.
      storeTester.dispatch(ChangeNameAction("1st"));
      expect(writeStateAndDb(storeTester, localDb), "(state:1st, db: 1st)");

      // A new throttle period started, so this state waits.
      storeTester.dispatch(ChangeNameAction("2nd"));
      expect(writeStateAndDb(storeTester, localDb), "(state:2nd, db: 1st)");

      // The second save happens when the throttle period ends.
      await waitUntilDbIs("2nd");
      printResults(persistor.persists);

      expect([for (final p in persistor.persists) p.name], ["1st", "2nd"]);
      expect(
        persistor.persists[1].time.difference(persistor.persists[0].time),
        greaterThanOrEqualTo(throttle - const Duration(milliseconds: 20)),
      );
    },
  );

  testWidgets("There is a 300 save duration, and no throttle. "
      "A first state change happens. A save starts immediately."
      "A second state change happens 100 millis after the first. "
      "No other state changes happen. "
      "A second save will happen at 300 millis. "
      "This second save is necessary to save the second state change. "
      "With no throttle the persistor never needs the clock, so this runs on "
      "fake time, and the timing is exact.", (tester) async {
    //
    List<String> results = [];

    await setupPersistorAndLocalDb(throttle: null, saveDuration: duration(300));

    // Saving the initial state takes 300 milliseconds of fake time.
    final created = createStoreTester();
    await tester.pump(duration(300));
    var storeTester = await created;

    /// Discard the time waiting for the saving of the initial state.
    await tester.pump(duration(300));

    // At 0 millis: (state:John, db: John)
    results.add(writeStateAndDb(storeTester, localDb));

    // At 0 millis the state is and the save starts: (state:1st, db: John)
    storeTester.dispatch(ChangeNameAction("1st"));
    results.add(writeStateAndDb(storeTester, localDb));

    // At 100 millis the state is initially unchanged (state:1st, db: John)
    await tester.pump(duration(100));
    results.add(writeStateAndDb(storeTester, localDb));

    // At 100 millis the state is changed, but the previous save hasn't finished: (state:2nd, db: John)
    storeTester.dispatch(ChangeNameAction("2nd"));
    results.add(writeStateAndDb(storeTester, localDb));

    // At 200 millis the state is unchanged: (state:2nd, db: John)
    await tester.pump(duration(100));
    results.add(writeStateAndDb(storeTester, localDb));

    // Right before 300 millis the state is unchanged: (state:2nd, db: John)
    await tester.pump(duration(80));
    results.add(writeStateAndDb(storeTester, localDb));

    // Right after 300 millis the 1st state is saved: (state:2nd, db: 1st)
    await tester.pump(duration(40));
    results.add(writeStateAndDb(storeTester, localDb));

    // It will take 300 millis more (until 600) to save the 2nd state.
    // So, at 580 millis we're still at (state:2nd, db: 1st)
    await tester.pump(duration(260));
    results.add(writeStateAndDb(storeTester, localDb));

    // At 620 we're finally finished: (state:2nd, db: 2nd)
    await tester.pump(duration(40));
    results.add(writeStateAndDb(storeTester, localDb));

    printResults(results);

    expect(
      results.join(),
      "(state:John, db: John)"
      "(state:1st, db: John)"
      "(state:1st, db: John)"
      "(state:2nd, db: John)"
      "(state:2nd, db: John)"
      "(state:2nd, db: John)"
      "(state:2nd, db: 1st)"
      "(state:2nd, db: 1st)"
      "(state:2nd, db: 2nd)",
    );
  });

  test(
    "There is a 60 second throttle. "
    "A state change waits for the throttle period, "
    "but a PersistAction saves it right away. "
    "The throttle is long so that no delay of the machine can end it.",
    () async {
      //
      await setupPersistorAndLocalDb(
        throttle: const Duration(seconds: 60),
        saveDuration: null,
      );

      var storeTester = await createStoreTester();
      expect(writeStateAndDb(storeTester, localDb), "(state:John, db: John)");
      persistor.persists.clear();

      // The throttle period started when the store was created, so this waits.
      storeTester.dispatch(ChangeNameAction("1st"));
      expect(writeStateAndDb(storeTester, localDb), "(state:1st, db: John)");

      // The PersistAction saves it right away.
      storeTester.dispatch(PersistAction());
      expect(writeStateAndDb(storeTester, localDb), "(state:1st, db: 1st)");

      // Lets that save finish.
      await pumpEventQueue();

      // A new throttle period started with that save, so this waits.
      storeTester.dispatch(ChangeNameAction("2nd"));
      expect(writeStateAndDb(storeTester, localDb), "(state:2nd, db: 1st)");

      // The PersistAction saves it right away, inside the throttle period.
      storeTester.dispatch(PersistAction());
      expect(writeStateAndDb(storeTester, localDb), "(state:2nd, db: 2nd)");

      // Nothing is left to save.
      await pumpEventQueue();
      expect([for (final p in persistor.persists) p.name], ["1st", "2nd"]);
    },
  );

  test('Test the persistor in the store holds the correct state.', () async {
    //
    await setupPersistorAndLocalDb();

    var initialState = AppState.initialState();

    var store = Store<AppState>(
      initialState: initialState,
      persistor: persistor,
    );

    // When the store is created with a Persistor, the store considers that the
    // provided initial-state was already persisted. You have to make sure this is the case.
    expect(store.getLastPersistedStateFromPersistor(), AppState.initialState());

    // Which means it doesn't save the initial-state automatically.
    var persistedState = await persistor.readState();
    expect(persistedState, isNull);

    var storeTester = StoreTester.from(store);

    storeTester.dispatch(ChangeNameAction("Mary"));
    TestInfo<AppState> info1 = await (storeTester.waitAllGetLast([
      ChangeNameAction,
    ]));
    expect(await storeTester.store.readStateFromPersistence(), info1.state);
    expect(
      store.getLastPersistedStateFromPersistor(),
      initialState.copy(name: "Mary"),
    );

    /// If we delete it, it will be null.
    storeTester.store.deleteStateFromPersistence();
    expect(store.getLastPersistedStateFromPersistor(), isNull);
  });
}

String writeStateAndDb(StoreTester<AppState> storeTester, LocalDb localDb) =>
    "("
    "state:${storeTester.state.name}, "
    "db: ${localDb.get(db: 'main', id: Id('name'))}"
    ")";

@immutable
class AppState {
  final String? name;

  AppState({this.name});

  static AppState initialState() {
    return AppState(name: "John");
  }

  AppState copy({String? name}) => AppState(name: name ?? this.name);

  @override
  String toString() => 'AppState{name: $name}';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppState &&
          runtimeType == other.runtimeType &&
          name == other.name;

  @override
  int get hashCode => name.hashCode;
}

class Id {
  final String uid;

  Id(this.uid);

  @override
  String toString() => 'Id{uid: $uid}';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Id && runtimeType == other.runtimeType && uid == other.uid;

  @override
  int get hashCode => uid.hashCode;
}

/// T must have [isEmpty] method.
abstract class LocalDb<T> {
  //
  Map<String, T> dbs = {};

  Set<String>? dbNames;

  bool get isEmpty => dbs.isEmpty || dbs.values.every((dynamic t) => t.isEmpty);

  bool get isNotEmpty => !isEmpty;

  T getDb(String? name) {
    T? db = dbs[name!];
    if (db == null) throw PersistException("Database '$name' does not exist.");
    return db;
  }

  /// This method Must be called right after instantiating the object.
  /// If it's overridden, you must call super in the beginning.
  Future<void> init(Iterable<String> dbNames) async {
    assert(dbNames.isNotEmpty);
    this.dbNames = dbNames.toSet();
  }

  Future<void> createDatabases();

  Future<void> deleteDatabases();

  Future<void> save({String? db, Id? id, required Object? info});

  Object? get({
    String? db,
    Id? id,
    Object orElse()?,
    Object deserializer(Object? obj)?,
  });

  Object? getOrThrow({String? db, Id? id, Object deserializer(Object? obj)?});
}

class NotFound {
  const NotFound();

  static const instance = NotFound();
}

class SavedInfo {
  //
  final Id id;
  final Object? info;

  SavedInfo(this.id, this.info);

  @override
  String toString() => identical(this, NotFound.instance)
      ? "SavedInfo{Not Found}"
      : 'SavedInfo{id: $id, info: $info}';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SavedInfo &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          info == other.info;

  @override
  int get hashCode => id.hashCode ^ info.hashCode;
}

class LocalDbInMemory extends LocalDb<List<SavedInfo>> {
  //

  /// Must be called right after instantiating the object.
  /// The databases will be created as `List<SavedInfo>`.
  @override
  Future<void> init(Iterable<String> dbNames) async {
    super.init(dbNames);

    if (dbs.isNotEmpty) throw PersistException("Databases not empty.");

    dbNames.forEach((dbName) {
      dbs[dbName] = [];
    });
  }

  @override
  Future<void> createDatabases() => throw AssertionError();

  @override
  Future<void> deleteDatabases() async =>
      dbs.values.forEach((db) => db.clear());

  @override
  Future<void> save({String? db, Id? id, required Object? info}) async {
    assert(db != null);
    assert(id != null);
    assert(info != null);

    var savedInfo = SavedInfo(id!, info);
    List<SavedInfo> dbObj = getDb(db);
    dbObj.add(savedInfo);
  }

  /// Searches the LAST change.
  /// If not found, returns NotFound.instance.
  /// Will return null if the saved value is null.
  @override
  Object? get({
    String? db,
    Id? id,
    Object orElse()?,
    Object deserializer(Object? obj)?,
  }) {
    assert(db != null);
    assert(id != null);

    List<SavedInfo> dbObj = getDb(db);

    for (int i = dbObj.length - 1; i >= 0; i--) {
      var savedInfo = dbObj[i];
      if (savedInfo.id == id) {
        return (deserializer == null)
            ? savedInfo.info
            : deserializer(savedInfo.info);
      }
    }
    if (orElse != null) {
      return orElse();
    } else {
      return NotFound.instance;
    }
  }

  /// Searches the LAST change.
  /// If not found, returns NotFound.instance.
  /// Will return null if the saved value is null.
  @override
  Object? getOrThrow({String? db, Id? id, Object deserializer(Object? obj)?}) {
    assert(db != null);
    assert(id != null);

    var value = get(db: db, id: id, deserializer: deserializer);

    if (value == NotFound.instance) {
      throw PersistException("Can't find: $id in db: $db.");
    } else {
      return value;
    }
  }
}

class MyPersistor implements Persistor<AppState> {
  //
  final Duration? _throttle;
  final Duration? _saveDuration;

  MyPersistor({Duration? throttle, Duration? saveDuration})
    : _throttle = throttle,
      _saveDuration = saveDuration;

  @override
  Duration? get throttle => _throttle;

  Duration? get saveDuration => _saveDuration;

  /// When each call to [persistDifference] started, and the name it persisted.
  final persists = <({DateTime time, String? name})>[];

  LocalDb? _localDb;

  LocalDb get localDb => _localDb ??= LocalDbInMemory();

  Future<void> init() async {
    localDb.init(["main", "students"]);
  }

  @override
  Future<void> saveInitialState(AppState? state) async {
    if (localDb.isNotEmpty) {
      throw PersistException("Store is already persisted.");
    } else {
      return persistDifference(lastPersistedState: null, newState: state);
    }
  }

  @override
  Future<void> persistDifference({
    AppState? lastPersistedState,
    required AppState? newState,
  }) async {
    assert(newState != null);
    persists.add((time: DateTime.now(), name: newState!.name));

    if (saveDuration != null) await Future.delayed(saveDuration!);

    if (lastPersistedState == null ||
        lastPersistedState.name != newState.name) {
      await localDb.save(db: "main", id: Id("name"), info: newState.name);
    }
  }

  @override
  Future<AppState?> readState() async {
    if (localDb.isEmpty) {
      return null;
    } else {
      return AppState(
        name: localDb.getOrThrow(db: "main", id: Id("name")) as String?,
      );
    }
  }

  @override
  Future<void> deleteState() async {
    localDb.deleteDatabases();
  }
}

class ChangeNameAction extends ReduxAction<AppState> {
  String name;

  ChangeNameAction(this.name);

  @override
  AppState reduce() => state.copy(name: name);
}

class X {
  int value = 0;

  void printValue(int v) {
    print('v = $v');
  }
}
