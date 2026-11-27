import 'package:flutter/material.dart';
import '../../../app/routes.dart';

class RegisterRoleScreen extends StatefulWidget {
  const RegisterRoleScreen({super.key});

  @override
  State<RegisterRoleScreen> createState() => _RegisterRoleScreenState();
}

class _RegisterRoleScreenState extends State<RegisterRoleScreen> {
  int? _hoveredIndex;
  int _selectedIndex = 0;

  final List<_RoleOption> _roles = const [
    _RoleOption(
      title: 'Pemilik Hewan',
      description:
          'Pemilik hewan yang merawat dan mengonsultasikan kesehatan peliharaan',
      assetPath: 'assets/images/role_owner.jpg',
      imageUrl:
          'https://images.unsplash.com/photo-1672363340353-e582a894b925?auto=format&fit=crop&w=800&q=85',
      fallbackIcon: Icons.pets_rounded,
      fallbackColor: Color(0xFF3B6E8C),
      routeName: AppRoutes.register,
    ),
    _RoleOption(
      title: 'Dokter Hewan',
      description: 'Dokter hewan yang melayani pasien dan konsultasi',
      assetPath: 'assets/images/role_doctor.jpg',
      imageUrl:
          'https://images.unsplash.com/photo-1628009368231-7bb7cfcb0def?auto=format&fit=crop&w=800&q=85',
      fallbackIcon: Icons.medical_services_rounded,
      fallbackColor: Color(0xFF2D6A6E),
      routeName: AppRoutes.doctorRegister,
    ),
    _RoleOption(
      title: 'Admin',
      description: 'Admin sistem yang membantu operasional dan verifikasi harian',
      assetPath: 'assets/images/role_admin.jpg',
      imageUrl:
          'https://images.unsplash.com/photo-1551836022-d5d88e9218df?auto=format&fit=crop&w=800&q=85',
      fallbackIcon: Icons.admin_panel_settings_rounded,
      fallbackColor: Color(0xFF4A5D4E),
      routeName: AppRoutes.adminRegister,
    ),
  ];

  void _onSelectRole(int index) {
    setState(() {
      _selectedIndex = index;
    });
    Navigator.pushNamed(context, _roles[index].routeName);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 36,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0F2646).withOpacity(0.05),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Logo HaloPet
                    Column(
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: const Color(0xFF45A5C7).withOpacity(0.12),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: const Icon(
                            Icons.pets_rounded,
                            size: 38,
                            color: Color(0xFF2B7A9B),
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'HALOPET',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.5,
                            color: Color(0xFF2B7A9B),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Judul & Subjudul
                    const Text(
                      'Daftar Sebagai',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F2646),
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Pilih peran Anda dalam sistem HaloPet',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: Color(0xFF7A93AA),
                      ),
                    ),
                    const SizedBox(height: 28),

                    // 3 Kartu Pilihan Role
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final isWide = constraints.maxWidth >= 560;
                        if (isWide) {
                          return IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: List.generate(_roles.length, (index) {
                                return Expanded(
                                  child: Padding(
                                    padding: EdgeInsets.only(
                                      left: index == 0 ? 0 : 8,
                                      right: index == _roles.length - 1 ? 0 : 8,
                                    ),
                                    child: _buildRoleCard(index),
                                  ),
                                );
                              }),
                            ),
                          );
                        } else {
                          return Column(
                            children: List.generate(_roles.length, (index) {
                              return Padding(
                                padding: EdgeInsets.only(
                                  bottom: index == _roles.length - 1 ? 0 : 16,
                                ),
                                child: _buildRoleCard(index),
                              );
                            }),
                          );
                        }
                      },
                    ),

                    const SizedBox(height: 32),

                    // Link Sudah punya akun? Login
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text(
                          'Sudah punya akun? ',
                          style: TextStyle(
                            color: Color(0xFF7A93AA),
                            fontSize: 13.5,
                          ),
                        ),
                        GestureDetector(
                          onTap: () {
                            if (Navigator.canPop(context)) {
                              Navigator.pop(context);
                            } else {
                              Navigator.pushReplacementNamed(
                                context,
                                AppRoutes.login,
                              );
                            }
                          },
                          child: const Text(
                            'Login',
                            style: TextStyle(
                              color: Color(0xFF45A5C7),
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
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

  Widget _buildRoleCard(int index) {
    final role = _roles[index];
    final isHighlighted =
        _hoveredIndex == index || (_hoveredIndex == null && _selectedIndex == index);

    final IconData mainIcon = index == 0
        ? Icons.pets_rounded
        : (index == 1
            ? Icons.medical_services_rounded
            : Icons.admin_panel_settings_rounded);
    final IconData badgeIcon = index == 0
        ? Icons.favorite_rounded
        : (index == 1 ? Icons.healing_rounded : Icons.verified_user_rounded);
    final Color primaryColor = index == 0
        ? const Color(0xFF0284C7)
        : (index == 1 ? const Color(0xFF0D9488) : const Color(0xFF4F46E5));
    final List<Color> bgGradient = index == 0
        ? const [Color(0xFFE0F2FE), Color(0xFFBAE6FD)]
        : (index == 1
            ? const [Color(0xFFCCFBF1), Color(0xFF99F6E4)]
            : const [Color(0xFFE0E7FF), Color(0xFFC7D2FE)]);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hoveredIndex = index),
      onExit: (_) => setState(() => _hoveredIndex = null),
      child: GestureDetector(
        onTap: () => _onSelectRole(index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isHighlighted
                  ? const Color(0xFF2563EB)
                  : const Color(0xFFE5E9F0),
              width: isHighlighted ? 1.8 : 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: isHighlighted
                    ? const Color(0xFF2563EB).withOpacity(0.10)
                    : Colors.black.withOpacity(0.03),
                blurRadius: isHighlighted ? 14 : 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Bagian atas kartu dalam bentuk logo saja (tanpa foto)
              Container(
                height: 175,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: bgGradient,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 74,
                          height: 74,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: primaryColor.withOpacity(0.18),
                                blurRadius: 14,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          child: Icon(
                            mainIcon,
                            size: 38,
                            color: primaryColor,
                          ),
                        ),
                        Positioned(
                          right: -2,
                          bottom: -2,
                          child: Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: primaryColor,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                            child: Icon(
                              badgeIcon,
                              size: 13,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        role.title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFF0F2646),
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Deskripsi bagian bawah putih
              Expanded(
                child: Container(
                  color: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 20,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    role.description,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFF7A93AA),
                      height: 1.45,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleOption {
  final String title;
  final String description;
  final String assetPath;
  final String imageUrl;
  final IconData fallbackIcon;
  final Color fallbackColor;
  final String routeName;

  const _RoleOption({
    required this.title,
    required this.description,
    required this.assetPath,
    required this.imageUrl,
    required this.fallbackIcon,
    required this.fallbackColor,
    required this.routeName,
  });
}
