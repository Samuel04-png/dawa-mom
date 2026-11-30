// Side-by-side review captures for postnatal baby mode. Not part of the normal
// suite. Regenerate with:
//   flutter test --update-goldens tool/postnatal_capture_test.dart
// Output: docs/postnatal-captures/*.png (synthetic data only).
import 'package:dawa_mom/backend/period_tracker_service.dart';
import 'package:dawa_mom/components/responsive/dawa_mom_responsive_shell.dart';
import 'package:dawa_mom/components/responsive/responsive_home_dashboard.dart';
import 'package:dawa_mom/design_system/dawa_design_tokens.dart';
import 'package:dawa_mom/features/appointments/data/appointment_repository.dart';
import 'package:dawa_mom/features/appointments/domain/appointment.dart';
import 'package:dawa_mom/features/child_health/data/child_health_repository.dart';
import 'package:dawa_mom/features/child_health/domain/child_records.dart';
import 'package:dawa_mom/features/child_health/domain/child_vaccine_card.dart';
import 'package:dawa_mom/features/child_health/presentation/dawa_record_birth_sheet.dart';
import 'package:dawa_mom/features/learning/data/dawa_learning_repository.dart';
import 'package:dawa_mom/features/period_tracker/presentation/dawa_cycle_tracker_page.dart';
import 'package:dawa_mom/features/profile/data/health_profile_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _client = SupabaseClient(
  'http://127.0.0.1:54321',
  'local-anon-key-for-postnatal-capture',
  authOptions: const AuthClientOptions(autoRefreshToken: false),
);

const _destinations = <DawaMomShellDestination>[
  DawaMomShellDestination(label: 'Home', icon: Icons.home_outlined, selectedIcon: Icons.home_rounded),
  DawaMomShellDestination(label: 'Track', icon: Icons.sync_outlined, selectedIcon: Icons.sync_rounded),
  DawaMomShellDestination(
      label: 'Care',
      icon: Icons.health_and_safety_outlined,
      selectedIcon: Icons.health_and_safety_rounded),
  DawaMomShellDestination(label: 'Learn', icon: Icons.menu_book_outlined, selectedIcon: Icons.menu_book_rounded),
  DawaMomShellDestination(label: 'Profile', icon: Icons.person_outline_rounded, selectedIcon: Icons.person_rounded),
];

DateTime _today() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    final poppins = FontLoader('Poppins')
      ..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Poppins-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Poppins-SemiBold.ttf'));
    await poppins.load();
  });

  Future<void> capture(
    WidgetTester tester,
    String name,
    Widget child, {
    double height = 844,
    Future<void> Function()? before,
  }) async {
    tester.view.physicalSize = Size(390 * 2, height * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: DawaTheme.light(),
      home: child,
    ));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    if (before != null) await before();
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        final image = (element.widget as Image).image;
        await precacheImage(image, element);
      }
    });
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../docs/postnatal-captures/$name.png'),
    );
    await tester.pumpWidget(const SizedBox.shrink());
  }

  Widget shell(int index, Widget child) => DawaMomResponsiveShell(
        currentIndex: index,
        destinations: _destinations,
        onDestinationSelected: (_) {},
        onLogout: () async {},
        child: child,
      );

  testWidgets('existing: Track pregnancy journey', (tester) async {
    await capture(
      tester,
      '01_existing_track_pregnancy',
      shell(1, DawaCycleTrackerPage(
        service: _Periods(),
        profileRepository: _Profile('pregnant'),
        childRepository: _Children(empty: true),
      )),
      before: () async {
        await tester.tap(find.byKey(const ValueKey('track-mode-1')));
        await tester.pumpAndSettle();
      },
    );
  });

  testWidgets('new: Track baby vaccination card and growth', (tester) async {
    await capture(
      tester,
      '02_new_track_baby',
      shell(1, DawaCycleTrackerPage(
        service: _Periods(),
        profileRepository: _Profile('postpartum'),
        childRepository: _Children(),
      )),
      height: 2600,
    );
  });

  testWidgets('existing: Home in pregnancy', (tester) async {
    await capture(
      tester,
      '03_existing_home_pregnancy',
      shell(0, DawaMomResponsiveDashboard(
        onOpenRudo: () {},
        appointmentRepository: _Appointments(),
        healthProfileRepository: _Profile('pregnant'),
        periodTrackerService: _Periods(),
        learningRepository: _Learning(),
        childHealthRepository: _Children(empty: true),
      )),
    );
  });

  testWidgets('new: Home in baby mode', (tester) async {
    await capture(
      tester,
      '04_new_home_baby',
      shell(0, DawaMomResponsiveDashboard(
        onOpenRudo: () {},
        appointmentRepository: _Appointments(),
        healthProfileRepository: _Profile('postpartum'),
        periodTrackerService: _Periods(),
        learningRepository: _Learning(),
        childHealthRepository: _Children(),
      )),
    );
  });

  testWidgets('new: record birth sheet', (tester) async {
    await capture(
      tester,
      '05_new_record_birth_sheet',
      Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: FilledButton(
              onPressed: () => showDawaRecordBirthSheet(context, repository: _Children()),
              child: const Text('open'),
            ),
          ),
        ),
      ),
      before: () async {
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
      },
    );
  });
}

class _Profile extends HealthProfileRepository {
  _Profile(this.status) : super(client: _client);

  final String status;

  @override
  Future<HealthProfileSnapshot> load() async => HealthProfileSnapshot(
        profile: const {
          'email': 'synthetic.mother@example.test',
          'display_name': 'Chipo Banda',
          'phone_number': '+260 97 000 0000',
        },
        mother: {
          'name': 'Chipo Banda',
          'date_of_birth': '1994-03-17',
          'address': 'Lusaka, Zambia',
          'pregnancy_status': status,
        },
        pregnancy: status == 'pregnant'
            ? {'estimated_due_date': _today().add(const Duration(days: 120)).toIso8601String()}
            : null,
        periodSettings: {
          'averageCycleLength': 28,
          'periodLength': 5,
          'isRegular': true,
          'lastPeriodStart': _today().subtract(const Duration(days: 14)),
        },
      );
}

class _Periods extends PeriodTrackerService {
  @override
  Future<Map<String, dynamic>?> loadUserSettings() async => {
        'averageCycleLength': 28,
        'periodLength': 5,
        'isRegular': true,
        'lastPeriodStart': _today().subtract(const Duration(days: 14)),
      };

  @override
  Future<List<PeriodRecord>> loadPeriodHistory() async => [
        PeriodRecord(
          startDate: _today().subtract(const Duration(days: 14)),
          endDate: _today().subtract(const Duration(days: 10)),
        ),
      ];

  @override
  Future<Map<String, dynamic>?> loadDailyData(DateTime date) async => null;
}

class _Appointments extends AppointmentRepository {
  _Appointments() : super(client: _client);

  @override
  Future<List<Appointment>> getAppointments() async => const [];
}

class _Learning extends DawaLearningRepository {
  @override
  Future<DawaLearningState> load() async =>
      const DawaLearningState(coins: 720, streak: 5, completedIds: {});
}

class _Children extends ChildHealthRepository {
  _Children({this.empty = false}) : super(client: _client);

  final bool empty;

  @override
  Future<ChildHealthSnapshot> load() async {
    if (empty) return const ChildHealthSnapshot.empty();
    final dob = _today().subtract(const Duration(days: 75));
    final older = _today().subtract(const Duration(days: 760));
    final schedule = <VaccineScheduleEntry>[
      for (final (i, (code, dose, label, age)) in const [
        ('BCG', 1, 'BCG', 0),
        ('OPV', 0, 'OPV 0', 0),
        ('OPV', 1, 'OPV 1', 42),
        ('PENTA', 1, 'Penta 1', 42),
        ('PCV', 1, 'PCV 1', 42),
        ('ROTA', 1, 'Rota 1', 42),
        ('OPV', 2, 'OPV 2', 70),
        ('PENTA', 2, 'Penta 2', 70),
        ('PCV', 2, 'PCV 2', 70),
        ('ROTA', 2, 'Rota 2', 70),
        ('OPV', 3, 'OPV 3', 98),
        ('PENTA', 3, 'Penta 3', 98),
        ('PCV', 3, 'PCV 3', 98),
        ('ROTA', 3, 'Rota 3', 98),
        ('IPV', 1, 'IPV 1', 98),
        ('MR', 1, 'MR 1', 274),
        ('MR', 2, 'MR 2', 548),
      ].indexed)
        VaccineScheduleEntry(
          vaccineCode: code,
          vaccineName: code,
          doseNumber: dose,
          doseLabel: label,
          ageInDays: age,
          displayOrder: i * 10,
        ),
    ];
    ImmunizationRecord given(String child, String code, int dose, DateTime on) =>
        ImmunizationRecord(
          id: '$child$code$dose',
          childId: child,
          vaccineCode: code,
          doseNumber: dose,
          dateGiven: on,
          facilityName: 'Chawama Health Post',
        );
    return ChildHealthSnapshot(
      children: [
        ChildProfile(
          id: 'mwila',
          name: 'Mwila',
          sex: ChildSex.female,
          dateOfBirth: dob,
          birthWeightKg: 3.1,
        ),
        ChildProfile(
          id: 'chanda',
          name: 'Chanda',
          sex: ChildSex.male,
          dateOfBirth: older,
          birthWeightKg: 3.4,
        ),
      ],
      schedule: schedule,
      immunizations: [
        given('mwila', 'BCG', 1, dob),
        given('mwila', 'OPV', 0, dob),
        for (final code in ['OPV', 'PENTA', 'PCV', 'ROTA'])
          given('mwila', code, 1, dob.add(const Duration(days: 43))),
      ],
      measurements: [
        for (final (days, weight, length) in const [
          (0, 3.1, 49.0),
          (43, 4.6, 55.0),
          (72, 5.4, 58.5),
        ])
          GrowthMeasurement(
            id: 'm$days',
            childId: 'mwila',
            measuredOn: dob.add(Duration(days: days)),
            weightKg: weight,
            lengthHeightCm: length,
            position: MeasurementPosition.lying,
          ),
      ],
    );
  }
}

// Keeps the analyzer aware that the vaccine card types are part of the capture.
// ignore: unused_element
typedef _Card = ChildVaccineCard;
