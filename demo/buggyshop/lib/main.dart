import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

/// Build-time clean-build switch (`--dart-define=CLEAN_BUILD=true` disables all bugs).
const bool kCleanBuild = bool.fromEnvironment('CLEAN_BUILD', defaultValue: false);

const Set<String> kDefaultPlantedBugs = <String>{
  'name_crash',
  'dead_continue',
  'profile_null',
  'cart_badge',
  'overlap',
  'unlabeled_cart',
  'rotation_loss',
};

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SemanticsBinding.instance.ensureSemantics();
  runApp(
    BuggyShopApp(
      enabledBugs: kCleanBuild ? const <String>{} : kDefaultPlantedBugs,
    ),
  );
}

class BuggyShopApp extends StatelessWidget {
  const BuggyShopApp({super.key, this.enabledBugs = kDefaultPlantedBugs});

  final Set<String> enabledBugs;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BuggyShop',
      theme: ThemeData.dark(useMaterial3: true),
      home: BuggyLoginScreen(enabledBugs: enabledBugs),
    );
  }
}

class BuggyLoginScreen extends StatefulWidget {
  const BuggyLoginScreen({super.key, required this.enabledBugs});

  final Set<String> enabledBugs;

  @override
  State<BuggyLoginScreen> createState() => _BuggyLoginScreenState();
}

class _BuggyLoginScreenState extends State<BuggyLoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  void _login() {
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;
    if (email == 'test@buggyshop.in' && pass == 'Buggy1234') {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => BuggyShopHomeScreen(enabledBugs: widget.enabledBugs),
        ),
      );
    } else {
      setState(() => _error = 'Invalid credentials. Try test@buggyshop.in / Buggy1234');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('BuggyShop Login')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: <Widget>[
          TextField(
            controller: _emailCtrl,
            decoration: const InputDecoration(labelText: 'Email'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _passCtrl,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Password'),
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: Colors.amber)),
          ],
          const SizedBox(height: 16),
          ElevatedButton(onPressed: _login, child: const Text('Login')),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      BuggySignupScreen(enabledBugs: widget.enabledBugs),
                ),
              );
            },
            child: const Text('Create account'),
          ),
        ],
      ),
    );
  }
}

class BuggySignupScreen extends StatefulWidget {
  const BuggySignupScreen({super.key, required this.enabledBugs});

  final Set<String> enabledBugs;

  @override
  State<BuggySignupScreen> createState() => _BuggySignupScreenState();
}

class _BuggySignupScreenState extends State<BuggySignupScreen> {
  static const _crashChannel = MethodChannel('com.smoothoperator.buggyshop/crash');
  final _stableNameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  String? _status;

  @override
  void dispose() {
    _stableNameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitName(String name) async {
    if (widget.enabledBugs.contains('name_crash')) {
      await _crashChannel.invokeMethod<bool>(
        'validateName',
        <String, Object?>{'name': name},
      );
    }
    if (!mounted) return;
    if (name.length > 60) {
      setState(() => _status = 'Name must be 60 characters or fewer.');
    } else {
      setState(() => _status = 'Account created!');
    }
  }

  @override
  Widget build(BuildContext context) {
    final deadContinue = widget.enabledBugs.contains('dead_continue');
    final rotationLoss = widget.enabledBugs.contains('rotation_loss');

    return Scaffold(
      appBar: AppBar(title: const Text('Create account')),
      body: OrientationBuilder(
        builder: (BuildContext ctx, Orientation _) {
          // Planted bug #7: controller recreated inside OrientationBuilder drops text on rotation.
          final nameCtrl =
              rotationLoss ? TextEditingController() : _stableNameCtrl;

          return ListView(
            padding: const EdgeInsets.all(20),
            children: <Widget>[
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Full name'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _phoneCtrl,
                decoration: const InputDecoration(labelText: 'Phone number'),
              ),
              if (_status != null) ...<Widget>[
                const SizedBox(height: 8),
                Text(_status!),
              ],
              const SizedBox(height: 16),
              ElevatedButton(
                // Planted bug #2: enabled button whose handler does nothing.
                onPressed: deadContinue
                    ? () {}
                    : () => _submitName(nameCtrl.text),
                child: const Text('Continue'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => _submitName(nameCtrl.text),
                child: const Text('Submit'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class BuggyShopHomeScreen extends StatefulWidget {
  const BuggyShopHomeScreen({super.key, required this.enabledBugs});

  final Set<String> enabledBugs;

  @override
  State<BuggyShopHomeScreen> createState() => _BuggyShopHomeScreenState();
}

class _BuggyShopHomeScreenState extends State<BuggyShopHomeScreen> {
  int _cartCount = 0;
  int _ignoredCounter = 0;

  void _addToCart() {
    setState(() {
      if (widget.enabledBugs.contains('cart_badge')) {
        // Planted bug #4: increments counter not displayed in cart badge.
        _ignoredCounter += 1;
      } else {
        _cartCount += 1;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final unlabeledCart = widget.enabledBugs.contains('unlabeled_cart');
    final overlap = widget.enabledBugs.contains('overlap');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Shop'),
        actions: <Widget>[
          Stack(
            alignment: Alignment.center,
            children: <Widget>[
              IconButton(
                // Planted bug #6: cart button missing semantic tooltip/label.
                tooltip: unlabeledCart ? null : 'Cart',
                icon: const Icon(Icons.shopping_cart),
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Cart items: $_cartCount ($_ignoredCounter)')),
                  );
                },
              ),
              Positioned(
                right: 6,
                top: 6,
                child: CircleAvatar(
                  radius: 8,
                  child: Text(
                    '$_cartCount',
                    style: const TextStyle(fontSize: 10),
                  ),
                ),
              ),
            ],
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      BuggyProfileScreen(enabledBugs: widget.enabledBugs),
                ),
              );
            },
            child: const Text('Profile'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Card(
            child: SizedBox(
              height: 92,
              child: overlap
                  // Planted bug #5: price text overlaps "Add" button on compact card.
                  ? Stack(
                      children: <Widget>[
                        const Positioned(
                          left: 16,
                          top: 16,
                          child: Text('Canvas bag'),
                        ),
                        const Positioned(
                          right: 48,
                          bottom: 20,
                          child: Text('₹1,500'),
                        ),
                        Positioned(
                          right: 12,
                          bottom: 12,
                          child: ElevatedButton(
                            onPressed: _addToCart,
                            child: const Text('Add'),
                          ),
                        ),
                      ],
                    )
                  : ListTile(
                      title: const Text('Canvas bag'),
                      subtitle: const Text('₹1,500'),
                      trailing: ElevatedButton(
                        onPressed: _addToCart,
                        child: const Text('Add'),
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () {},
            child: const Text('Pay now'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      BuggyLoginScreen(enabledBugs: widget.enabledBugs),
                ),
              );
            },
            child: const Text('Logout'),
          ),
        ],
      ),
    );
  }
}

class BuggyProfileScreen extends StatelessWidget {
  const BuggyProfileScreen({super.key, required this.enabledBugs});

  final Set<String> enabledBugs;

  @override
  Widget build(BuildContext context) {
    final String? city = enabledBugs.contains('profile_null') ? null : 'Bengaluru';

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('Name: Test User'),
            const SizedBox(height: 8),
            // Planted bug #3: renders literal "City: null".
            Text('City: $city'),
          ],
        ),
      ),
    );
  }
}
