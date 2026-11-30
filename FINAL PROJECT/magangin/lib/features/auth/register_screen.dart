
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../repositories/interfaces/auth_repository.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  final _namaLengkapController = TextEditingController();
  final _namaPanggilanController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _kampusController = TextEditingController();
  final _jurusanController = TextEditingController();

  bool _obscurePassword = true;
  bool _isLoading = false;

  static const Color background = Color(0xFFF0F5FC);
  static const Color white = Color(0xFFFFFFFF);
  static const Color navy = Color(0xFF142C50);
  static const Color blue = Color(0xFF3478D4);
  static const Color secondary = Color(0xFF5B6B85);
  static const Color inputBackground = Color(0xFFF3F6FC);
  static const Color inputBorder = Color(0xFFE2E8F4);

  @override
  void dispose() {
    _namaLengkapController.dispose();
    _namaPanggilanController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _kampusController.dispose();
    _jurusanController.dispose();

    super.dispose();
  }

  // PROSES REGISTER
  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final authRepository = context.read<AuthRepository>();

      final result = await authRepository.signUp(
        email: _emailController.text.trim(),
        password: _passwordController.text,
        fullName: _namaLengkapController.text.trim(),
        role: 'student',
        university: _kampusController.text.trim(),
        major: _jurusanController.text.trim(),
      );

      if (!mounted) return;

      if (result.requiresEmailConfirmation) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Registrasi berhasil. Silakan periksa email untuk mengonfirmasi akun, lalu masuk.',
            ),
            duration: Duration(seconds: 5),
          ),
        );

        context.go('/login');
        return;
      }

      if (result.profile != null) {
        context.go('/home');
        return;
      }

      throw Exception(
        'Registrasi berhasil, tetapi profil belum tersedia.',
      );
    } catch (error) {
      if (!mounted) return;

      final message = error.toString().replaceFirst('Exception: ', '');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Widget _buildField({
    required String label,
    required String hint,
    required IconData icon,
    required TextEditingController controller,
    TextInputType keyboardType = TextInputType.text,
    bool isPassword = false,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: navy,
          ),
        ),
        const SizedBox(height: 5),
        SizedBox(
          height: 38,
          child: TextFormField(
            controller: controller,
            keyboardType: keyboardType,
            obscureText: isPassword && _obscurePassword,
            validator: validator,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 13,
              color: navy,
            ),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: secondary,
              ),
              prefixIcon: Icon(icon, size: 18, color: secondary),
              prefixIconConstraints: const BoxConstraints(minWidth: 38),
              suffixIcon: isPassword
                  ? IconButton(
                padding: EdgeInsets.zero,
                onPressed: () {
                  setState(() {
                    _obscurePassword = !_obscurePassword;
                  });
                },
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 18,
                  color: secondary,
                ),
              )
                  : null,
              suffixIconConstraints: const BoxConstraints(minWidth: 38),
              filled: true,
              fillColor: inputBackground,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 8,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: inputBorder),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: inputBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: blue, width: 1.3),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Colors.red),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Colors.red),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: RegisterDotPatternPainter(),
            ),
          ),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 12,
              ),
              child: Column(
                children: [
                  // Header
                  Row(
                    children: [
                      const Icon(
                        Icons.devices_outlined,
                        color: secondary,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Daftar Magangin',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 18,
                          fontWeight: FontWeight.w500,
                          color: secondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Card Register
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 18,
                    ),
                    decoration: BoxDecoration(
                      color: background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: inputBorder, width: 1),
                    ),
                    child: Column(
                      children: [
                        // Logo
                        Image.asset(
                          'assets/image/logo.png',
                          width: 60,
                          height: 60,
                          fit: BoxFit.contain,
                        ),
                        const SizedBox(height: 10),

                        // Judul
                        const Text(
                          'Daftar Akun Magangin',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: navy,
                          ),
                        ),
                        const SizedBox(height: 3),

                        // Subtitle
                        const Text(
                          'Mulai perjalanan kariermu sekarang',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 13,
                            fontWeight: FontWeight.w400,
                            color: secondary,
                          ),
                        ),
                        const SizedBox(height: 18),

                        // Form
                        Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildField(
                                label: 'Nama Lengkap',
                                hint: 'Contoh: Budi Santoso',
                                icon: Icons.person_outline,
                                controller: _namaLengkapController,
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Nama lengkap wajib diisi';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 12),

                              _buildField(
                                label: 'Nama Panggilan',
                                hint: 'Contoh: Budi',
                                icon: Icons.badge_outlined,
                                controller: _namaPanggilanController,
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Nama panggilan wajib diisi';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 12),

                              _buildField(
                                label: 'Email',
                                hint: 'nama@universitas.ac.id',
                                icon: Icons.mail_outline,
                                controller: _emailController,
                                keyboardType: TextInputType.emailAddress,
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Email wajib diisi';
                                  }

                                  if (!RegExp(
                                    r'^[\w\.-]+@[\w\.-]+\.\w+$',
                                  ).hasMatch(value.trim())) {
                                    return 'Format email tidak valid';
                                  }

                                  return null;
                                },
                              ),
                              const SizedBox(height: 12),

                              _buildField(
                                label: 'Password',
                                hint: 'Minimal 6 karakter',
                                icon: Icons.lock_outline,
                                controller: _passwordController,
                                isPassword: true,
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'Password wajib diisi';
                                  }

                                  if (value.length < 6) {
                                    return 'Password minimal 6 karakter';
                                  }

                                  return null;
                                },
                              ),
                              const SizedBox(height: 12),

                              _buildField(
                                label: 'Kampus',
                                hint: 'Contoh: Universitas Indonesia',
                                icon: Icons.school_outlined,
                                controller: _kampusController,
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Kampus wajib diisi';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 12),

                              _buildField(
                                label: 'Jurusan',
                                hint: 'Contoh: Ilmu Komputer',
                                icon: Icons.menu_book_outlined,
                                controller: _jurusanController,
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Jurusan wajib diisi';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 18),

                              // Tombol Daftar
                              SizedBox(
                                width: double.infinity,
                                height: 38,
                                child: ElevatedButton(
                                  onPressed: _isLoading ? null : _register,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: blue,
                                    foregroundColor: white,
                                    elevation: 2,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: _isLoading
                                      ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: white,
                                    ),
                                  )
                                      : const Text(
                                    'Daftar',
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),

                        // Footer
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text(
                              'Sudah punya akun? ',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: secondary,
                              ),
                            ),
                            GestureDetector(
                              onTap: () => context.go('/login'),
                              child: const Text(
                                'Masuk',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: blue,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 42),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Dot pattern background
class RegisterDotPatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFE2E8F4)
      ..style = PaintingStyle.fill;

    const spacing = 18.0;

    for (double x = 0; x < size.width; x += spacing) {
      for (double y = 0; y < size.height; y += spacing) {
        canvas.drawCircle(Offset(x, y), 1.1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
