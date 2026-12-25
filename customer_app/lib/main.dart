import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'cart_provider.dart';
import 'theme.dart';
import 'screens/main_screen.dart';
import 'screens/auth_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Larger image memory cache so dashboard & category images render instantaneously
  PaintingBinding.instance.imageCache.maximumSize = 400;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 150 * 1024 * 1024;
  final cartProvider = CartProvider();
  await cartProvider.initSession();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: cartProvider),
      ],
      child: const KiranaCustomerApp(),
    ),
  );
}

class KiranaCustomerApp extends StatelessWidget {
  const KiranaCustomerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "DMR Kirana's",
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: Consumer<CartProvider>(
        builder: (context, cart, _) {
          if (cart.currentUser == null) {
            return const AuthScreen();
          }
          return const MainScreen();
        },
      ),
    );
  }
}
