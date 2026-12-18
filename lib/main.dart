import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'data.dart';
import 'reminder.dart';
import 'ui.dart';
import 'planner.dart';
import 'play.dart';

late Database store;
final messages = GlobalKey<ScaffoldMessengerState>();
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  store = await openStore();
  final prefs = await SharedPreferences.getInstance();
  FirebaseMessaging.onBackgroundMessage(backgroundReminder);
  FirebaseMessaging.onMessage.listen((m) async {
    if (await verifyDevice(m)) return;
    messages.currentState?.showSnackBar(
      SnackBar(content: Text(m.notification?.body ?? 'Studia')),
    );
  });
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => Settings(prefs)),
        ChangeNotifierProvider(create: (_) => WorkspaceTabs()),
      ],
      child: const Studia(),
    ),
  );
}

class WorkspaceTabs extends ChangeNotifier {
  int index = 0;
  void select(int value) {
    if (index != value) {
      index = value;
      notifyListeners();
    }
  }
}

class Studia extends StatelessWidget {
  const Studia({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<Settings>();
    final colors =
        ColorScheme.fromSeed(
          seedColor: const Color(0xff52407d),
          brightness: s.dark ? Brightness.dark : Brightness.light,
        ).copyWith(
          surface: s.dark ? const Color(0xff201e28) : Colors.white,
          primary: s.dark ? const Color(0xffd5c3ff) : const Color(0xff553989),
        );
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: colors.outlineVariant),
    );
    return MaterialApp(
      scaffoldMessengerKey: messages,
      debugShowCheckedModeBanner: false,
      title: 'Studia',
      locale: Locale(s.en ? 'en' : 'id'),
      supportedLocales: const [Locale('id'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        colorScheme: colors,
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: colors.surface,
          enabledBorder: border,
          border: border,
          focusedBorder: border.copyWith(
            borderSide: BorderSide(color: colors.primary, width: 2),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(48, 52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          height: 74,
          backgroundColor: colors.surface,
          indicatorColor: colors.primaryContainer,
          elevation: 0,
        ),
        chipTheme: ChipThemeData(
          showCheckmark: false,
          shape: const StadiumBorder(),
          side: BorderSide.none,
          backgroundColor: colors.surface,
          selectedColor: colors.primaryContainer,
        ),
        listTileTheme: ListTileThemeData(
          iconColor: colors.primary,
          subtitleTextStyle: TextStyle(
            color: colors.onSurfaceVariant,
            fontSize: 13,
            height: 1.5,
          ),
        ),
        scaffoldBackgroundColor: s.dark
            ? const Color(0xff201c28)
            : const Color(0xfff8f6f2),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          centerTitle: false,
          scrolledUnderElevation: 0,
        ),
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final email = TextEditingController(), pass = TextEditingController();
  bool register = false, busy = false;
  late final auth = FirebaseAuth.instance.authStateChanges();
  @override
  void dispose() {
    email.dispose();
    pass.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Settings>(), t = s.tr;
    return StreamBuilder<User?>(
      stream: auth,
      builder: (c, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final uid =
            snap.data?.uid ??
            ((s.prefs.getBool('local') ?? false) ? 'local' : null);
        if (uid != null) {
          return ChangeNotifierProvider(
            key: ValueKey(uid),
            create: (_) => Planner(uid, store, s.prefs),
            child: const Session(),
          );
        }
        return sheet(
          'studia ✦',
          [
            StudyCover(
              title: t('Satu hari,\nsatu rencana.', 'One day,\none plan.'),
              detail: t(
                'Jadwal, tugas, dan catatan kuliah',
                'Classes, assignments and notes',
              ),
            ),
            heading(
              register
                  ? t('Buat akun', 'Create account')
                  : t('Selamat datang', 'Welcome'),
            ),
            field(email, 'Email', type: TextInputType.emailAddress),
            field(pass, t('Kata sandi', 'Password'), secure: true),
            FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      if (!email.text.contains('@') || pass.text.length < 6) {
                        context.msg(
                          t(
                            'Periksa email dan kata sandi (min. 6)',
                            'Check email and password (min. 6)',
                          ),
                        );
                        return;
                      }
                      setState(() => busy = true);
                      try {
                        final a = FirebaseAuth.instance;
                        if (register) {
                          await a.createUserWithEmailAndPassword(
                            email: email.text.trim(),
                            password: pass.text,
                          );
                        } else {
                          await a.signInWithEmailAndPassword(
                            email: email.text.trim(),
                            password: pass.text,
                          );
                        }
                        register = false;
                        pass.clear();
                      } on FirebaseAuthException catch (e) {
                        if (c.mounted) c.msg('Firebase · ${e.code}');
                      } finally {
                        if (mounted) setState(() => busy = false);
                      }
                    },
              child: Text(
                register ? t('Daftar', 'Register') : t('Masuk', 'Sign in'),
              ),
            ),
            TextButton(
              onPressed: () => setState(() => register = !register),
              child: Text(
                register
                    ? t('Sudah punya akun', 'I have an account')
                    : t('Daftar', 'Register'),
              ),
            ),
            OutlinedButton(
              onPressed: busy
                  ? null
                  : () async {
                      await s.prefs.setBool('local', true);
                      if (mounted) setState(() {});
                    },
              child: Text(t('Gunakan profil lokal', 'Use local profile')),
            ),
            Text(
              t(
                'Profil lokal dipakai bersama di HP ini dan tidak tersinkron.',
                'Local profile is shared on this device and does not sync.',
              ),
            ),
          ],
          actions: [
            TextButton(
              onPressed: () => s.toggle('en'),
              child: Text(s.en ? 'ID' : 'EN'),
            ),
          ],
        );
      },
    );
  }
}

class Session extends StatefulWidget {
  const Session({super.key});
  @override
  State<Session> createState() => _SessionState();
}

class _SessionState extends State<Session> {
  late final p = context.p;
  late final loaded = p.load();
  late final stream = p.local ? null : p.items.snapshots();
  Object? seen;
  late final retry = Timer.periodic(const Duration(seconds: 45), (_) {
    if (p.pending.isNotEmpty) {
      p.sync();
    }
    p.redraw();
  });
  StreamSubscription<String>? tokens;

  @override
  void initState() {
    super.initState();
    retry;
    if (!p.local) {
      // Registration token required by the course and FCM HTTP v1 sender.
      // ignore: deprecated_member_use
      tokens = FirebaseMessaging.instance.onTokenRefresh.listen((v) {
        if (p.prefs.getBool('notify:${p.uid}') == true) saveToken(v);
      });
    }
  }

  @override
  void dispose() {
    retry.cancel();
    tokens?.cancel();
    super.dispose();
  }

  Future<void> saveToken(String value) async {
    final id = p.prefs.getString('device') ?? const Uuid().v4();
    await p.prefs.setString('device', id);
    await p.prefs.setBool('notify:${p.uid}', true);
    await p.items.parent!.collection('devices').doc(id).set({
      'token': value,
      'requestedAt': now,
      'enabled': true,
      'confirmed': false,
      'uid': p.uid,
      'en': p.prefs.getBool('en') ?? false,
      'quiet': p.profile['quiet'] ?? true,
    });
    if (mounted) setState(() {});
  }

  Future<void> notify() async {
    final t = context.t;
    try {
      final service = FirebaseMessaging.instance;
      final permission = await service.requestPermission();
      if (permission.authorizationStatus != AuthorizationStatus.authorized) {
        throw Exception();
      }
      // Keep token-based FCM compatible with the practicum sender.
      // ignore: deprecated_member_use
      final token = await service.getToken();
      if (token == null) throw Exception();
      await saveToken(token).timeout(const Duration(seconds: 12));
      if (mounted) {
        context.msg(
          t('Menunggu verifikasi perangkat', 'Waiting for device verification'),
        );
      }
    } catch (_) {
      if (mounted) {
        context.msg(
          t('Periksa izin dan jaringan', 'Check permission and connection'),
        );
      }
    }
  }

  Future<void> logout() async {
    if (p.demo) {
      Navigator.pop(context);
      return;
    }
    context.read<WorkspaceTabs>().select(0);
    final s = context.read<Settings>();
    if (p.local) {
      await s.prefs.setBool('local', false);
      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const AuthGate()),
          (_) => false,
        );
      }
      return;
    }
    final id = s.prefs.getString('device');
    if (id != null && s.prefs.getBool('notify:${p.uid}') == true) {
      await s.prefs.setBool('notify:${p.uid}', false);
      try {
        await p.items.parent!
            .collection('devices')
            .doc(id)
            .delete()
            .timeout(const Duration(seconds: 5));
        // Revoke the legacy registration token on sign out.
        // ignore: deprecated_member_use
        await FirebaseMessaging.instance.deleteToken();
      } catch (_) {
        if (mounted) {
          context.msg(
            context.t('Token belum dicabut', 'Token removal pending'),
          );
        }
      }
    }
    await FirebaseAuth.instance.signOut();
  }

  void create() {
    showModalBottomSheet<void>(
      context: context,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final k in ['task', 'note', 'schedule', 'course', 'focus'])
                ListTile(
                  leading: const Icon(Icons.add),
                  title: Text(kindName(context, k)),
                  onTap: () {
                    Navigator.pop(c);
                    context.go(
                      k == 'focus' ? const FocusPage() : Editor({'kind': k}),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget profile() {
    final s = context.watch<Settings>(), t = s.tr;
    return sheet(t('Saya', 'Me'), [
      StudyCover(
        title: p.profile['name'],
        detail: 'Level ${p.level}   /   ${p.sum("xp")} XP',
      ),
      const SizedBox(height: 12),
      LinearProgressIndicator(
        value: (p.sum('xp') % 500) / 500,
        minHeight: 7,
        borderRadius: BorderRadius.circular(8),
      ),
      ListTile(
        leading: CircleAvatar(
          backgroundColor: Colors
              .primaries[(p.profile['frame'] ?? 0) % Colors.primaries.length]
              .shade200,
          child: CircleAvatar(
            radius: 16,
            child: Text(p.profile['avatar'] ?? '✦'),
          ),
        ),
        title: Text(t('Edit profil', 'Edit profile')),
        subtitle: Text('Lv ${p.level}    ✦ ${p.sum("sparks")}'),
        trailing: const Icon(Icons.edit),
        onTap: () => context.go(const Welcome()),
      ),
      ListTile(
        leading: const Icon(Icons.pets),
        title: Text(p.profile['pet']),
        subtitle: Text(
          t('Kostum, ruang dan evolusi', 'Outfits, rooms and evolution'),
        ),
        onTap: () => context.go(const Companion()),
      ),
      ListTile(
        leading: const Icon(Icons.insights),
        title: Text(t('Progres dan misi', 'Progress and quests')),
        onTap: () => context.go(const Review()),
      ),
      SwitchListTile(
        title: const Text('English'),
        value: s.en,
        onChanged: (_) => s.toggle('en'),
      ),
      SwitchListTile(
        title: Text(t('Tema gelap', 'Dark theme')),
        value: s.dark,
        onChanged: (_) => s.toggle('dark'),
      ),
      Consumer<Planner>(
        builder: (_, q, _) => SwitchListTile(
          title: Text(t('Kurangi gerakan', 'Reduce motion')),
          value: q.profile['reduce'] == true,
          onChanged: (v) => q.setProfile({'reduce': v}),
        ),
      ),
      heading(t('Sinkronisasi', 'Sync')),
      if (p.local)
        Text(
          t(
            'Profil lokal · hanya perangkat ini',
            'Local profile · this device only',
          ),
        )
      else ...[
        Consumer<Planner>(
          builder: (_, q, child) => ListTile(
            title: Text('${q.pending.length} ${t("tertunda", "pending")}'),
            subtitle: Text(
              q.failed
                  ? t('Periksa jaringan', 'Check connection')
                  : q.synced == 0
                  ? '—'
                  : '${MaterialLocalizations.of(context).formatMediumDate(date(q.synced))}  ·  ${TimeOfDay.fromDateTime(date(q.synced)).format(context)}',
            ),
            trailing: IconButton(
              tooltip: t('Sinkronkan sekarang', 'Sync now'),
              onPressed: q.working ? null : q.sync,
              icon: const Icon(Icons.sync),
            ),
          ),
        ),
        Consumer<Planner>(
          builder: (c, q, _) => SwitchListTile(
            title: Text(t('Jam tenang', 'Quiet hours')),
            subtitle: const Text('22.00 – 07.00 WITA'),
            value: q.profile['quiet'] != false,
            onChanged: (v) async {
              await q.setProfile({'quiet': v});
              final id = q.prefs.getString('device');
              if (id != null && q.prefs.getBool('notify:${q.uid}') == true) {
                try {
                  await q.items.parent!
                      .collection('devices')
                      .doc(id)
                      .update({'quiet': v})
                      .timeout(const Duration(seconds: 10));
                } catch (_) {
                  if (c.mounted) {
                    c.msg(
                      t(
                        'Periksa koneksi pengingat',
                        'Check reminder connection',
                      ),
                    );
                  }
                }
              }
            },
          ),
        ),
        StreamBuilder(
          stream: p.items.parent!
              .collection('devices')
              .doc(p.prefs.getString('device') ?? 'unregistered')
              .snapshots(),
          builder: (ctx, snapshot) {
            final data = snapshot.data?.data();
            final enabled = data?['enabled'] == true;
            final confirmed = enabled && data?['confirmed'] == true;
            return Column(
              children: [
                if (enabled)
                  ListTile(
                    leading: Icon(
                      confirmed
                          ? Icons.notifications_active
                          : Icons.hourglass_top,
                    ),
                    title: Text(
                      confirmed
                          ? t('Perangkat terverifikasi', 'Device verified')
                          : t('Menunggu verifikasi', 'Verification pending'),
                    ),
                    subtitle: Text(
                      t(
                        'Pengiriman memerlukan server pengingat aktif.',
                        'Delivery requires the reminder server to be online.',
                      ),
                    ),
                  ),
                if (!confirmed)
                  TextButton(
                    onPressed: notify,
                    child: Text(
                      enabled
                          ? t('Coba lagi', 'Retry')
                          : t('Aktifkan pengingat', 'Enable reminders'),
                    ),
                  ),
                if (enabled)
                  TextButton(
                    onPressed: () async {
                      final id = p.prefs.getString('device');
                      if (id == null) return;
                      try {
                        await p.prefs.setBool('notify:${p.uid}', false);
                        await p.items.parent!
                            .collection('devices')
                            .doc(id)
                            .delete()
                            .timeout(const Duration(seconds: 10));
                      } catch (_) {
                        if (ctx.mounted) {
                          ctx.msg(t('Periksa koneksi', 'Check connection'));
                        }
                      }
                    },
                    child: Text(
                      t('Nonaktifkan pengingat', 'Disable reminders'),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
      if (!p.demo)
        OutlinedButton.icon(
          icon: const Icon(Icons.school_outlined),
          label: Text(t('Buka demo', 'Open demo')),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => MultiProvider(
                providers: [
                  ChangeNotifierProvider(create: (_) => WorkspaceTabs()),
                  ChangeNotifierProvider(
                    create: (_) => Planner('demo', store, s.prefs),
                  ),
                ],
                child: const Session(),
              ),
            ),
          ),
        ),
      OutlinedButton(
        onPressed: logout,
        child: Text(
          p.demo ? t('Tutup demo', 'Close demo') : t('Keluar', 'Sign out'),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.watch<Settings>().tr;
    context.select<Planner, int>((q) => q.profile['updated'] ?? 0);
    return FutureBuilder(
      future: loaded,
      builder: (c, s) {
        if (s.hasError) return Center(child: Text(s.error.toString()));
        if (s.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        return StreamBuilder(
          stream: stream,
          builder: (c, snapshot) {
            if (snapshot.hasData && seen != snapshot.data) {
              seen = snapshot.data;
              final rows = snapshot.data!.docs.map((e) => e.data()).toList();
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) p.merge(rows);
              });
            }
            if (c.watch<Planner>().profile['name'] == null) {
              return const Welcome(first: true);
            }
            final tab = c.watch<WorkspaceTabs>().index;
            return Scaffold(
              body: Column(
                children: [
                  Expanded(
                    child: switch (tab) {
                      0 => const Home(),
                      1 => const Agenda(),
                      3 => const Browse(),
                      _ => profile(),
                    },
                  ),
                  if (p.demo)
                    SizedBox(
                      width: double.infinity,
                      child: Material(
                        color: Theme.of(c).colorScheme.primaryContainer,
                        child: Text(
                          t(
                            'DEMO   ·   Data contoh sementara',
                            'DEMO   ·   Temporary examples',
                          ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              bottomNavigationBar: NavigationBar(
                selectedIndex: tab,
                onDestinationSelected: (v) =>
                    v == 2 ? create() : c.read<WorkspaceTabs>().select(v),
                destinations: [
                  NavigationDestination(
                    icon: const Icon(Icons.home_outlined),
                    label: t('Beranda', 'Home'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.event_note),
                    label: t('Agenda', 'Planner'),
                  ),
                  NavigationDestination(
                    icon: CircleAvatar(
                      backgroundColor: Theme.of(c).colorScheme.primary,
                      foregroundColor: Theme.of(c).colorScheme.onPrimary,
                      child: const Icon(Icons.add_rounded, size: 30),
                    ),
                    label: t('Buat', 'Create'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.edit_note),
                    label: t('Catatan', 'Notes'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.person_outline),
                    label: t('Saya', 'Me'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class Welcome extends StatefulWidget {
  final bool first;
  const Welcome({super.key, this.first = false});
  @override
  State<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<Welcome> {
  late final name = TextEditingController(text: context.p.profile['name']),
      pet = TextEditingController(text: context.p.profile['pet']);
  late int frame = context.p.profile['frame'] ?? 0;
  late String avatar = context.p.profile['avatar'] ?? '✦';
  @override
  void dispose() {
    name.dispose();
    pet.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.watch<Settings>().tr;
    return sheet('studia ✦', [
      Center(child: art('05', 9, height: 170)),
      heading(t('Kenalan dulu, yuk!', 'Meet your companion')),
      field(name, t('Nama kamu', 'Your name')),
      field(pet, t('Nama teman belajar', 'Companion name')),
      Wrap(
        spacing: 10,
        children: [
          for (final a in ['✦', '🌻', '🐈', '🌙', '🍀'])
            ChoiceChip(
              label: Text(a),
              selected: a == avatar,
              onSelected: (_) => setState(() => avatar = a),
            ),
        ],
      ),
      Text(t('Bingkai avatar', 'Avatar frame')),
      Wrap(
        children: [
          for (final i in [0, 3, 6, 9, 12, 15])
            IconButton(
              tooltip: '${t("Bingkai", "Frame")} ${i + 1}',
              onPressed: () => setState(() => frame = i),
              icon: CircleAvatar(
                radius: 16,
                backgroundColor: Colors.primaries[i].shade200,
                child: frame == i
                    ? const Icon(Icons.check, color: Colors.black, size: 18)
                    : null,
              ),
            ),
        ],
      ),
      FilledButton(
        onPressed: () async {
          if (name.text.trim().isEmpty || pet.text.trim().isEmpty) {
            context.msg(t('Isi kedua nama', 'Enter both names'));
            return;
          }
          await context.p.setProfile({
            'name': name.text.trim(),
            'pet': pet.text.trim(),
            'avatar': avatar,
            'frame': frame,
          });
          if (context.mounted && !widget.first) Navigator.pop(context);
        },
        child: Text(t('Simpan', 'Save')),
      ),
    ]);
  }
}
