import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../auth_provider.dart';
import '../../../features/reporting/widgets/reporting_ui.dart';
import '../../../features/resources/models/campus.dart';

// Public registration screen restricted to the 'reporter' role.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  String _affiliation = 'student';

  String? _campusId;

  late final Future<List<Campus>> _campuses;

  @override
  void initState() {
    super.initState();

    _campuses = context
        .read<AuthProvider>()
        .getActiveCampuses();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    final success = await auth.register(
      fullName: _nameController.text,
      email: _emailController.text,
      password: _passwordController.text,
      affiliation: _affiliation,
      campusId: _campusId,
    );
    if (!mounted) return;
    if (success) {
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            auth.errorMessage ?? 'Registration failed',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = context.watch<AuthProvider>().isLoading;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Account'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Image.asset(
                  'assets/images/tarfix_logo.png',
                  width: 100,
                  height: 100,
                  fit: BoxFit.contain,
                  semanticLabel: 'TARFix logo',
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Reporter Registration',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'Create an account to report and track campus maintenance issues.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Full Name',
                ),
                validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email',
                ),
                validator: (v) =>
                (v == null || !v.contains('@')) ? 'Enter a valid email' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _passwordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Password',
                ),
                validator: (v) =>
                (v == null || v.length < 6) ? 'Minimum 6 characters' : null,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _affiliation,
                decoration: const InputDecoration(
                  labelText: 'Affiliation',
                ),
                items: const [
                  DropdownMenuItem(value: 'student', child: Text('Student')),
                  DropdownMenuItem(value: 'staff', child: Text('Staff')),
                  DropdownMenuItem(value: 'external', child: Text('External')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _affiliation = v);
                },
              ),
              const SizedBox(height: 16),
              FutureBuilder<List<Campus>>(
                future: _campuses,
                builder: (context, snapshot) {
                  if (snapshot.connectionState ==
                      ConnectionState.waiting) {
                    return const Center(
                      child: CircularProgressIndicator(),
                    );
                  }
                  if (snapshot.hasError) {
                    return const Text('Unable to load campuses');
                  }
                  final campuses = snapshot.data ?? [];
                  return DropdownButtonFormField<String>(
                    initialValue: _campusId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Campus (Optional)',
                    ),
                    items: [
                      const DropdownMenuItem<String>(
                        value: null,
                        child: Text('No campus selected'),
                      ),
                      ...campuses.map((campus) {
                        return DropdownMenuItem<String>(
                          value: campus.id,
                          child: Text(campus.name),
                        );
                      }),
                    ],
                    onChanged: (value) {
                      setState(() {
                        _campusId = value;
                      });
                    },
                  );
                },
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: isLoading ? null : _handleRegister,
                child: ReportingUi.buttonContent(
                  loading: isLoading,
                  label: 'Register',
                  loadingLabel: 'Registering...',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}