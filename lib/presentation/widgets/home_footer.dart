import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class HomeFooter extends StatelessWidget {
  final Map<String, dynamic> settings;
  String setting(String key, String fallback) { final value = settings[key]?.toString().trim() ?? ''; return value.isEmpty ? fallback : value; }
  Future<void> openExternal(BuildContext context, String value) async {
    final uri = Uri.tryParse(value);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return;
    try { if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return; } catch (_) {}
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Unable to open link')));
  }
  final VoidCallback onHome;
  final VoidCallback onProducts;
  final VoidCallback onAccount;
  final VoidCallback onOrders;

  const HomeFooter({
    super.key,
    required this.onHome,
    this.settings = const {},
    required this.onProducts,
    required this.onAccount,
    required this.onOrders,
  });

  static const _navy = Color(0xFF061A38);
  static const _gold = Color(0xFFD4A017);
  static const _muted = Color(0xFFCBD5E1);

  void _open(BuildContext context, String route) {
    Navigator.of(context, rootNavigator: true).pushNamed(route);
  }

  Widget _heading(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        title,
        style: const TextStyle(
          color: _gold,
          fontSize: 13,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _link(String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            height: 1.4,
          ),
        ),
      ),
    );
  }

  Widget _contact(IconData icon, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: _gold, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: SelectableText(
              value,
              style: const TextStyle(
                color: _muted,
                fontSize: 13,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: _navy,
      padding: const EdgeInsets.fromLTRB(18, 24, 18, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Image.asset(
                'assets/logo.png',
                width: 58,
                height: 58,
                fit: BoxFit.contain,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  setting('site_name', 'AS MOBITECH'),
                  style: TextStyle(
                    color: _gold,
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            setting('site_name', 'AS Mobile Accessories'),
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            setting('site_tagline', 'Wholesale Mobile Accessories B2B Store'),
            style: TextStyle(
              color: _muted,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 18),
          const Divider(color: Colors.white24),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _heading('QUICK LINKS'),
                    _link('Home', onHome),
                    _link('All Products', onProducts),
                    _link('My Account', onAccount),
                    _link('My Orders', onOrders),
                    _link('Track Order', onOrders),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _heading('CUSTOMER SUPPORT'),
                    _link(
                      'About Us',
                      () => _open(context, '/about-us'),
                    ),
                    _link(
                      'Contact Us',
                      () => _open(context, '/help-support'),
                    ),
                    _link(
                      'Help Center',
                      () => _open(context, '/help-support'),
                    ),
                    _link(
                      'Shipping & Returns',
                      () => _open(context, '/help-support'),
                    ),
                    _link(
                      'FAQ',
                      () => _open(context, '/help-support'),
                    ),
                    _link(
                      'Privacy Policy',
                      () => _open(context, '/privacy-policy'),
                    ),
                    _link(
                      'Terms of Service',
                      () => _open(context, '/terms-conditions'),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(color: Colors.white24),
          const SizedBox(height: 16),
          _heading('GET IN TOUCH'),
          _contact(
            Icons.phone_outlined,
            setting('contact_phone', '+91 9030630760'),
          ),
          _contact(
            Icons.email_outlined,
            setting('business_support_email', 'asmobileaccessories.support@gmail.com'),
          ),
          _contact(
            Icons.location_on_outlined,
            '10-13-123, Girmajipet, Warangal',
          ),
          _contact(
            Icons.language,
            'asmobitech.in',
          ),
          _link('WhatsApp: +91 9949602514', () => openExternal(context, 'https://wa.me/919949602514')),
          if (setting('business_play_store_url', setting('play_store_url', '')).isNotEmpty) _link('Google Play', () => openExternal(context, setting('business_play_store_url', setting('play_store_url', '')))),
          if (setting('business_app_store_url', setting('app_store_url', '')).isNotEmpty) _link('App Store', () => openExternal(context, setting('business_app_store_url', setting('app_store_url', '')))),
          _link(
            'Contact our support team',
            () => _open(context, '/help-support'),
          ),
          const SizedBox(height: 12),
          const Divider(color: Colors.white24),
          const SizedBox(height: 12),
          Center(
            child: Text(
              '© ${DateTime.now().year} ${setting('site_name', 'AS Mobile Accessories')}. '
              'All rights reserved.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _muted,
                fontSize: 11,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
