import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:animate_do/animate_do.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/custom_button.dart';

class WelcomeSlide {
  final String title;
  final String subtitle;
  final String tag;
  final String description;
  final String imageUrl;
  final Widget previewBadge;

  const WelcomeSlide({
    required this.title,
    required this.subtitle,
    required this.tag,
    required this.description,
    required this.imageUrl,
    required this.previewBadge,
  });
}

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onPageChanged(int index) {
    setState(() => _currentPage = index);
  }

  void _navigateToAuth() {
    context.go('/login');
  }

  void _nextPage() {
    if (_currentPage < 3) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeInOutCubic,
      );
    } else {
      _navigateToAuth();
    }
  }

  @override
  Widget build(BuildContext context) {
    final slides = [
      // Slide 1: Global eSIM Roaming & Travel
      WelcomeSlide(
        title: 'Instant Global eSIMs',
        subtitle: 'Connect Anywhere in Seconds',
        tag: '5G GLOBAL ROAMING • 190+ COUNTRIES',
        description:
            'Activate high-speed 4G & 5G data across 190+ countries in seconds. Scan your GSMA QR code, install your profile, and ditch high roaming charges forever.',
        imageUrl:
            'https://images.unsplash.com/photo-1488646953014-85cb44e25828?q=80&w=1200&auto=format&fit=crop',
        previewBadge: _buildEsimGlassBadge(),
      ),

      // Slide 2: Virtual Phone Numbers & Global Presence
      WelcomeSlide(
        title: 'Virtual Phone Numbers',
        subtitle: 'Your Private Global Presence',
        tag: 'PRIVATE SECOND LINE • 50+ COUNTRIES',
        description:
            'Rent or purchase verified mobile, local, and toll-free numbers from 50+ countries. Keep your personal number private with full SMS and voice calling.',
        imageUrl:
            'https://images.unsplash.com/photo-1573496359142-b8d87734a5a2?q=80&w=1200&auto=format&fit=crop',
        previewBadge: _buildNumberGlassBadge(),
      ),

      // Slide 3: In-App VoIP & Messaging
      WelcomeSlide(
        title: 'In-App VoIP & Messaging',
        subtitle: 'Crystal-Clear HD Audio & Chat',
        tag: 'HD WEBRTC VOICE • TWO-WAY SMS',
        description:
            'Make and receive voice calls over WebRTC and exchange two-way SMS directly inside Simsdey with low per-minute rates and real-time delivery receipts.',
        imageUrl:
            'https://images.unsplash.com/photo-1577563908411-5077b6dc7624?q=80&w=1200&auto=format&fit=crop',
        previewBadge: _buildCallsGlassBadge(),
      ),

      // Slide 4: Multi-Currency Smart Wallet
      WelcomeSlide(
        title: 'Multi-Currency Wallet',
        subtitle: 'Fair, Transparent Pay-As-You-Go',
        tag: 'TRANSPARENT BILLING • ZERO HIDDEN FEES',
        description:
            'Fund seamlessly via Stripe, Apple Pay, Paystack, Flutterwave, or Mobile Money (M-Pesa, MoMo). Enjoy atomic micro-billing with transparent carrier pricing.',
        imageUrl:
            'https://images.unsplash.com/photo-1559526324-4b87b5e36e44?q=80&w=1200&auto=format&fit=crop',
        previewBadge: _buildWalletGlassBadge(),
      ),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFF090D16),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Full Cover Image Slider with Dark Gradient Overlay
          PageView.builder(
            controller: _pageController,
            itemCount: slides.length,
            onPageChanged: _onPageChanged,
            itemBuilder: (context, index) {
              final slide = slides[index];

              return Stack(
                fit: StackFit.expand,
                children: [
                  // Full Cover Real-Life Image
                  Image.network(
                    slide.imageUrl,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: double.infinity,
                    loadingBuilder: (context, child, progress) {
                      if (progress == null) return child;
                      return Container(
                        color: const Color(0xFF090D16),
                        child: const Center(
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.primary,
                          ),
                        ),
                      );
                    },
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xFF1E293B), Color(0xFF090D16)],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                      );
                    },
                  ),

                  // Heavy Dark Overlay for Maximum Contrast & Readability
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0.0, 0.22, 0.50, 0.78, 1.0],
                        colors: [
                          Colors.black.withAlpha(210), // Top bar area
                          Colors.black.withAlpha(120), // Photo viewing area
                          Colors.black.withAlpha(190), // Feature badge background
                          const Color(0xFF090D16).withAlpha(245), // Text background
                          const Color(0xFF090D16), // Solid bottom for controls
                        ],
                      ),
                    ),
                  ),

                  // Slide Typography & Feature Badge
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24.0),
                      child: Column(
                        children: [
                          // Top bar spacing
                          const SizedBox(height: 64),

                          const Spacer(),

                          // Floating Glass Telecom Feature Badge
                          ZoomIn(
                            key: ValueKey('badge-$index'),
                            duration: const Duration(milliseconds: 450),
                            child: slide.previewBadge,
                          ),

                          const SizedBox(height: 20),

                          // Subtitle Pill
                          FadeInDown(
                            key: ValueKey('subtitle-$index'),
                            duration: const Duration(milliseconds: 350),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withAlpha(35),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: AppColors.primary.withAlpha(90),
                                ),
                              ),
                              child: Text(
                                slide.tag,
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                  color: AppColors.primaryLight,
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 10),

                          // Title
                          FadeInUp(
                            key: ValueKey('title-$index'),
                            duration: const Duration(milliseconds: 400),
                            child: Text(
                              slide.title,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.7,
                                color: Colors.white,
                              ),
                            ),
                          ),

                          const SizedBox(height: 8),

                          // Description
                          FadeInUp(
                            key: ValueKey('desc-$index'),
                            duration: const Duration(milliseconds: 450),
                            child: Text(
                              slide.description,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w400,
                                height: 1.5,
                                color: Colors.white70,
                              ),
                            ),
                          ),

                          // Bottom controls spacing
                          const SizedBox(height: 125),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),

          // 2. Fixed Top Bar: Brand Logo + Skip Button
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    FadeInLeft(
                      duration: const Duration(milliseconds: 400),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.primary.withAlpha(120),
                                  blurRadius: 12,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.asset(
                                'assets/icons/icon_rounded_1024.png',
                                width: 36,
                                height: 36,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  return Container(
                                    color: AppColors.primary,
                                    child: const Icon(
                                      Icons.bolt_rounded,
                                      color: AppColors.onPrimary,
                                      size: 20,
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            AppConstants.appName,
                            style: GoogleFonts.poppins(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FadeInRight(
                      duration: const Duration(milliseconds: 400),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.black.withAlpha(100),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: TextButton(
                          onPressed: _navigateToAuth,
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.primaryLight,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Skip',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(Icons.arrow_forward_ios, size: 11, color: Colors.white70),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 3. Fixed Bottom Bar: Slider Indicators & Action Buttons
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Centered Slider Indicators
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        slides.length,
                        (index) => AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          height: 7,
                          width: _currentPage == index ? 28 : 7,
                          decoration: BoxDecoration(
                            color: _currentPage == index
                                ? AppColors.primary
                                : Colors.white30,
                            borderRadius: BorderRadius.circular(4),
                            boxShadow: _currentPage == index
                                ? [
                                    BoxShadow(
                                      color: AppColors.primary.withAlpha(150),
                                      blurRadius: 8,
                                    )
                                  ]
                                : null,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 18),

                    // Bottom Action Buttons
                    _currentPage == 3
                        ? CustomButton(
                            label: 'Get Started with Simsdey',
                            icon: Icons.rocket_launch,
                            onPressed: _navigateToAuth,
                          )
                        : Row(
                            children: [
                              if (_currentPage > 0)
                                Padding(
                                  padding: const EdgeInsets.only(right: 12),
                                  child: IconButton(
                                    onPressed: () {
                                      _pageController.previousPage(
                                        duration: const Duration(milliseconds: 300),
                                        curve: Curves.easeInOut,
                                      );
                                    },
                                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                                    style: IconButton.styleFrom(
                                      backgroundColor: Colors.white12,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        side: const BorderSide(color: Colors.white24),
                                      ),
                                    ),
                                  ),
                                ),
                              Expanded(
                                child: CustomButton(
                                  label: 'Continue',
                                  icon: Icons.arrow_forward,
                                  onPressed: _nextPage,
                                ),
                              ),
                            ],
                          ),
                    const SizedBox(height: 6),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Floating Glass Badge: Slide 1 - eSIM
  Widget _buildEsimGlassBadge() {
    return Container(
      width: 250,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A).withAlpha(220),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.primary.withAlpha(120), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withAlpha(50),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '5G ULTRA',
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: AppColors.onPrimary,
                  ),
                ),
              ),
              const Icon(Icons.wifi, color: AppColors.primary, size: 18),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white10,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.primary.withAlpha(80)),
                ),
                child: const Icon(Icons.qr_code_2, color: AppColors.primary, size: 28),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'USA • 10 GB Data',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'Instant GSMA Activation',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: Colors.white60,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Floating Glass Badge: Slide 2 - Virtual Numbers
  Widget _buildNumberGlassBadge() {
    return Container(
      width: 250,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A).withAlpha(220),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.primary.withAlpha(120), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withAlpha(50),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('🇬🇧', style: TextStyle(fontSize: 20)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primary.withAlpha(40),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppColors.primary.withAlpha(90)),
                ),
                child: Text(
                  'UK Mobile',
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryLight,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '+44 7911 123456',
            style: GoogleFonts.spaceGrotesk(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _buildMiniBadge('✓ Voice Calls', AppColors.primary),
              const SizedBox(width: 6),
              _buildMiniBadge('✓ Two-Way SMS', AppColors.secondaryLight),
            ],
          ),
        ],
      ),
    );
  }

  // Floating Glass Badge: Slide 3 - VoIP & SMS
  Widget _buildCallsGlassBadge() {
    return Container(
      width: 250,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A).withAlpha(220),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.primary.withAlpha(120), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withAlpha(50),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.phone_in_talk, color: AppColors.onPrimary, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'HD VoIP Call • 03:42',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'WebRTC Encrypted',
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        color: AppColors.success,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white10,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(Icons.chat_bubble_outline, size: 12, color: AppColors.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '"Your OTP is 849201"',
                    style: GoogleFonts.poppins(
                      fontSize: 10.5,
                      fontStyle: FontStyle.italic,
                      color: Colors.white70,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Floating Glass Badge: Slide 4 - Smart Wallet
  Widget _buildWalletGlassBadge() {
    return Container(
      width: 250,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A).withAlpha(220),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.primary.withAlpha(120), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withAlpha(50),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Simsdey Pay',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Colors.white70,
                ),
              ),
              const Icon(Icons.contactless, color: AppColors.primary, size: 18),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Balance',
                    style: GoogleFonts.poppins(fontSize: 10, color: Colors.white54),
                  ),
                  Text(
                    '\$45.50',
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white12,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'Cards • MoMo',
                  style: GoogleFonts.poppins(
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMiniBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withAlpha(30),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: color.withAlpha(70)),
      ),
      child: Text(
        text,
        style: GoogleFonts.poppins(
          fontSize: 9.5,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
