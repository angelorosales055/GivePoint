import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final bg = AppColors.backgroundOf(context);
    final card = AppColors.cardOf(context);
    final border = AppColors.borderOf(context);
    final primaryText = AppColors.headingOf(context);
    final bodyText = AppColors.textPrimaryOf(context);
    final muted = AppColors.textMutedOf(context);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: card,
        title: const Text('Terms & Conditions'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: AppColors.heroGradient,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.gavel_rounded, color: Colors.white, size: 22),
                        SizedBox(width: 8),
                        Text(
                          'GIVEPOINT TERMS OF USE',
                          style: TextStyle(
                            color: Color(0xFFBDF5D3),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Safe, verified, and transparent community giving.',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        height: 1.25,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Effective December 2026 · Davao City & Philippines',
                      style: TextStyle(
                        color: Color(0xFFD6F3E2),
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _TermsSectionCard(
                card: card,
                border: border,
                headingColor: primaryText,
                bodyColor: bodyText,
                number: '1',
                title: 'Acceptance of Terms',
                body:
                    'By creating an account, signing in with email or Google, or using the GivePoint: Donation Center Locator application, you agree to comply with these Terms & Conditions. If you do not agree, please discontinue use of the app.',
              ),
              _TermsSectionCard(
                card: card,
                border: border,
                headingColor: primaryText,
                bodyColor: bodyText,
                number: '2',
                title: 'Purpose & Role-Based Access',
                body:
                    'GivePoint connects Donors with verified barangays, schools, medical centers, animal shelters, and community organizations accepting in-kind donations. Users must select their accurate role (Donor or Charity Organization) during sign-up. Administrator accounts are strictly managed by the platform owner.',
              ),
              _TermsSectionCard(
                card: card,
                border: border,
                headingColor: primaryText,
                bodyColor: bodyText,
                number: '3',
                title: 'Donor Responsibilities',
                body:
                    'Donors are encouraged to verify each center’s accepted item categories, operating hours, and contact number before traveling. GivePoint provides location, live routing, and verified center listings for convenience, but does not process monetary payments or guarantee real-time capacity at drop-off sites.',
              ),
              _TermsSectionCard(
                card: card,
                border: border,
                headingColor: primaryText,
                bodyColor: bodyText,
                number: '4',
                title: 'Organization Verification & Accuracy',
                body:
                    'Charity Organization Representatives must submit truthful address, contact, schedule, and item information together with an authentic proof of legitimacy (PDF, JPG, or PNG). Submissions remain hidden from donors until reviewed and approved by an Administrator. Organizations must promptly update or deactivate listings when their status changes.',
              ),
              _TermsSectionCard(
                card: card,
                border: border,
                headingColor: primaryText,
                bodyColor: bodyText,
                number: '5',
                title: 'Privacy, Security & Location Use',
                body:
                    'GPS location is used solely to display your position on the map, sort nearby donation centers, and calculate road routes to your chosen destination. All user passwords are encrypted using secure industry-standard hashing, and uploaded proof documents are stored privately for authorized verification review only.',
              ),
              _TermsSectionCard(
                card: card,
                border: border,
                headingColor: primaryText,
                bodyColor: bodyText,
                number: '6',
                title: 'Moderation & Account Suspension',
                body:
                    'GivePoint Administrators reserve the right to reject incomplete or fraudulent registrations, edit inaccurate listings, remove non-compliant centers, and suspend or delete accounts that violate community safety or submit falsified documents.',
              ),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  'Questions? Contact the GivePoint Administration team.',
                  style: TextStyle(fontSize: 12.5, color: muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TermsSectionCard extends StatelessWidget {
  const _TermsSectionCard({
    required this.card,
    required this.border,
    required this.headingColor,
    required this.bodyColor,
    required this.number,
    required this.title,
    required this.body,
  });

  final Color card;
  final Color border;
  final Color headingColor;
  final Color bodyColor;
  final String number;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Text(
                  number,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: headingColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.5,
              color: bodyColor,
            ),
          ),
        ],
      ),
    );
  }
}
