import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const FantasyCricketApp());
}

class FantasyCricketApp extends StatelessWidget {
  const FantasyCricketApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Fantasy Cricket',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
        useMaterial3: true,
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.data == null) {
          return const SignInPage();
        }
        return const HomePage();
      },
    );
  }
}

class SignInPage extends StatefulWidget {
  const SignInPage({super.key});

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  String? _errorText;

  Future<void> _signIn({required bool createAccount}) async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorText = null;
    });

    try {
      final auth = FirebaseAuth.instance;
      final email = _emailController.text.trim();
      final password = _passwordController.text.trim();

      UserCredential cred;
      if (createAccount) {
        cred = await auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );

        await FirebaseFirestore.instance
            .collection('users')
            .doc(cred.user!.uid)
            .set({
          'uid': cred.user!.uid,
          'email': email,
          'name': email.split('@').first,
        }, SetOptions(merge: true));
      } else {
        cred = await auth.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      }
    } on FirebaseAuthException catch (e) {
      setState(() {
        _errorText = e.message;
      });
    } catch (e) {
      setState(() {
        _errorText = 'Something went wrong. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Card(
            margin: const EdgeInsets.all(24),
            elevation: 4,
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Fantasy Cricket',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _emailController,
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) {
                        if (v == null || v.isEmpty) return 'Enter email';
                        if (!v.contains('@')) return 'Enter valid email';
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Password',
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) {
                        if (v == null || v.length < 6) {
                          return 'Min 6 characters';
                        }
                        return null;
                      },
                    ),
                    if (_errorText != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _errorText!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: _isLoading
                                ? null
                                : () => _signIn(createAccount: false),
                            child: _isLoading
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text('Sign In'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _isLoading
                                ? null
                                : () => _signIn(createAccount: true),
                            child: const Text('Create Account'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with SingleTickerProviderStateMixin {
  String? _selectedMatchId;

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser!;

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Fantasy Cricket'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'My Team'),
              Tab(text: 'Live Points'),
              Tab(text: 'Leaderboard'),
              Tab(text: 'AI Insights'),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.logout),
              onPressed: () => FirebaseAuth.instance.signOut(),
            ),
          ],
        ),
        body: Column(
          children: [
            _MatchSelector(
              selectedMatchId: _selectedMatchId,
              onChanged: (value) {
                setState(() {
                  _selectedMatchId = value;
                });
              },
            ),
            const Divider(height: 1),
            Expanded(
              child: TabBarView(
                children: [
                  TeamTab(userId: user.uid, matchId: _selectedMatchId),
                  LivePointsTab(matchId: _selectedMatchId),
                  LeaderboardTab(matchId: _selectedMatchId),
                  AiInsightsTab(matchId: _selectedMatchId),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MatchSelector extends StatelessWidget {
  final String? selectedMatchId;
  final ValueChanged<String?> onChanged;

  const _MatchSelector({
    required this.selectedMatchId,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 64,
      child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('matches').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data?.docs ?? [];
          if (docs.isEmpty) {
            return const Center(child: Text('No matches configured'));
          }

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                const Text('Match:'),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: selectedMatchId ?? docs.first.id,
                    items: [
                      for (final doc in docs)
                        DropdownMenuItem(
                          value: doc.id,
                          child: Text(doc.id),
                        ),
                    ],
                    onChanged: onChanged,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class TeamTab extends StatefulWidget {
  final String userId;
  final String? matchId;

  const TeamTab({
    super.key,
    required this.userId,
    required this.matchId,
  });

  @override
  State<TeamTab> createState() => _TeamTabState();
}

class _TeamTabState extends State<TeamTab> {
  final _formKey = GlobalKey<FormState>();
  final _playersController = TextEditingController();
  final _captainController = TextEditingController();
  final _viceCaptainController = TextEditingController();
  bool _saving = false;

  Future<void> _saveTeam() async {
    if (widget.matchId == null) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _saving = true;
    });

    try {
      final players = _playersController.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();

      final teamRef = FirebaseFirestore.instance.collection('teams').doc();
      await teamRef.set({
        'team_id': teamRef.id,
        'user_id': widget.userId,
        'match_id': widget.matchId,
        'players': players,
        'captain': _captainController.text.trim(),
        'vice_captain': _viceCaptainController.text.trim(),
      }, SetOptions(merge: true));
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.matchId == null) {
      return const Center(child: Text('Select a match to create a team'));
    }

    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        children: [
          Form(
            key: _formKey,
            child: Column(
              children: [
                TextFormField(
                  controller: _playersController,
                  decoration: const InputDecoration(
                    labelText: 'Player IDs (comma separated)',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Enter at least one player ID';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _captainController,
                  decoration: const InputDecoration(
                    labelText: 'Captain Player ID',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _viceCaptainController,
                  decoration: const InputDecoration(
                    labelText: 'Vice-captain Player ID',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: _saving ? null : _saveTeam,
                    child: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Save Team'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('teams')
                  .where('user_id', isEqualTo: widget.userId)
                  .where('match_id', isEqualTo: widget.matchId)
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snapshot.data!.docs;
                if (docs.isEmpty) {
                  return const Center(child: Text('No team created yet'));
                }
                return ListView.builder(
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final data = docs[index].data();
                    final players = (data['players'] as List<dynamic>? ?? [])
                        .cast<String>();

                    return Card(
                      child: ListTile(
                        title: Text('Team ${data['team_id']}'),
                        subtitle: Text('Players: ${players.join(', ')}'),
                        trailing: Text(
                          'Pts: ${(data['total_points'] ?? 0).toStringAsFixed(1)}',
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class LivePointsTab extends StatelessWidget {
  final String? matchId;

  const LivePointsTab({super.key, required this.matchId});

  @override
  Widget build(BuildContext context) {
    if (matchId == null) {
      return const Center(child: Text('Select a match to view live points'));
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('matches')
          .doc(matchId)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final data = snapshot.data!.data();
        if (data == null) {
          return const Center(child: Text('No live data yet'));
        }

        final status = data['status'] ?? 'UNKNOWN';
        final liveStats = Map<String, dynamic>.from(
          data['live_stats'] as Map? ?? {},
        );
        final players = Map<String, dynamic>.from(
          liveStats['players'] as Map? ?? {},
        );

        return Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Status: $status'),
              const SizedBox(height: 12),
              const Text(
                'Player Live Stats',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView(
                  children: players.entries.map((entry) {
                    final pid = entry.key;
                    final stats = Map<String, dynamic>.from(
                      entry.value as Map? ?? {},
                    );
                    return Card(
                      child: ListTile(
                        title: Text('Player $pid'),
                        subtitle: Text(
                          'Runs: ${stats['runs'] ?? 0}, '
                          '4s: ${stats['fours'] ?? 0}, '
                          '6s: ${stats['sixes'] ?? 0}, '
                          'Wkts: ${stats['wickets'] ?? 0}, '
                          'Ct: ${stats['catches'] ?? 0}',
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class LeaderboardTab extends StatelessWidget {
  final String? matchId;

  const LeaderboardTab({super.key, required this.matchId});

  @override
  Widget build(BuildContext context) {
    if (matchId == null) {
      return const Center(child: Text('Select a match to see leaderboard'));
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('leaderboard')
          .where('match_id', isEqualTo: matchId)
          .orderBy('rank')
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snapshot.data!.docs;
        if (docs.isEmpty) {
          return const Center(child: Text('No leaderboard yet'));
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final data = docs[index].data();
            final rank = data['rank'] ?? index + 1;
            final totalPoints =
                (data['total_points'] is num) ? data['total_points'] as num : 0;

            return Card(
              child: ListTile(
                leading: CircleAvatar(
                  child: Text(rank.toString()),
                ),
                title: Text('User ${data['user_id']}'),
                subtitle: Text('Total points: ${totalPoints.toStringAsFixed(1)}'),
              ),
            );
          },
        );
      },
    );
  }
}

class AiInsightsTab extends StatelessWidget {
  final String? matchId;

  const AiInsightsTab({super.key, required this.matchId});

  @override
  Widget build(BuildContext context) {
    if (matchId == null) {
      return const Center(child: Text('Select a match to see AI insights'));
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('ai_insights')
          .where('match_id', isEqualTo: matchId)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs = snapshot.data!.docs;
        if (docs.isEmpty) {
          return const Center(child: Text('No insights yet'));
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final data = docs[index].data();
            final predicted =
                (data['predicted_points'] is num) ? data['predicted_points'] as num : 0;
            final form = (data['form_index'] is num) ? data['form_index'] as num : 0;
            final captainProb = (data['captain_probability'] is num)
                ? data['captain_probability'] as num
                : 0;
            final risk =
                (data['risk_score'] is num) ? data['risk_score'] as num : 0;

            return Card(
              child: ListTile(
                title: Text('Player ${data['player_id']}'),
                subtitle: Text(
                  'Predicted: ${predicted.toStringAsFixed(1)} pts, '
                  'Form: ${(form * 100).toStringAsFixed(0)}%, '
                  'Captain chance: ${(captainProb * 100).toStringAsFixed(0)}%, '
                  'Risk: ${(risk * 100).toStringAsFixed(0)}%',
                ),
              ),
            );
          },
        );
      },
    );
  }
}

