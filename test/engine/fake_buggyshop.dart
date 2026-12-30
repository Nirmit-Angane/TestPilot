import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testpilot/core/constants/channel_constants.dart';

/// A stand-in for demo/buggyshop/lib/main.dart behind the native channel.
/// A field's node text is its label until something is typed, then the value,
/// which is the case that used to make TestPilot fill a field twice.
class FakeBuggyShop {
  FakeBuggyShop({this.backsToExit = 1, this.ignoresFreshStart = false});

  /// An app that comes back logged in even after a fresh start.
  final bool ignoresFreshStart;

  /// Back presses on the first screen before the app closes. 2 is "press back
  /// again to exit"; a huge number is an app that keeps its state on Back.
  final int backsToExit;
  int _rootBacks = 0;

  static const String package = 'com.smoothoperator.buggyshop';

  final List<String> _routes = <String>['login'];
  final Map<String, String> _values = <String, String>{};
  String? _error;
  String? _status;
  bool _closed = false;
  Map<String, void Function()> _taps = <String, void Function()>{};
  Map<String, String> _fields = <String, String>{};

  /// Names submitted on "Create account".
  final List<String> submittedNames = <String>[];
  int launches = 0;

  /// A slow phone: this many screen reads are empty after a fresh start.
  int slowStartReads = 0;
  int _blankLeft = 0;

  /// Back pressed while the app had no window yet.
  bool backWhileLoading = false;

  void install() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel(ChannelConstants.nativeMethodChannel),
          _handle,
        );
  }

  Future<Object?> _handle(MethodCall call) async {
    final args = call.arguments as Map<Object?, Object?>? ?? const {};
    switch (call.method) {
      case ChannelConstants.methodGetScreen:
        if (_blankLeft > 0) {
          _blankLeft -= 1;
          return <String, Object?>{'packageName': package, 'nodes': <Object?>[]};
        }
        return _screen();
      case ChannelConstants.methodPerformAction:
        final id = args['nodeId'] as String?;
        if (args['actionType'] == 'type') {
          final field = _fields[id];
          if (field != null) _values[field] = args['text'] as String;
        } else if (args['actionType'] == 'tap') {
          _rootBacks = 0;
          _taps[id]?.call();
        }
        return <String, Object?>{'schemaVersion': 1, 'ok': true};
      case ChannelConstants.methodGlobalAction:
        if (_blankLeft > 0) backWhileLoading = true;
        if (_routes.length > 1) {
          _leave();
        } else if (++_rootBacks >= backsToExit) {
          _closed = true;
        }
        return true;
      case ChannelConstants.methodLaunchApp:
        launches += 1;
        if (args['fresh'] == true) _blankLeft = slowStartReads;
        if (_closed || (args['fresh'] == true && !ignoresFreshStart)) {
          _closed = false;
          _rootBacks = 0;
          _routes
            ..clear()
            ..add('login');
          _values.clear();
          _error = null;
          _status = null;
        }
        return null;
      case ChannelConstants.methodWaitForIdle:
        return true;
      default:
        return null;
    }
  }

  void _leave() {
    if (_routes.removeLast() == 'signup') {
      _values.remove('Full name');
      _values.remove('Phone number');
      _status = null;
    }
  }

  Map<String, Object?> _screen() {
    final nodes = <Map<String, Object?>>[];
    _taps = <String, void Function()>{};
    _fields = <String, String>{};
    var row = 0;

    String add(String? text, {bool button = false, bool field = false}) {
      final id = 'n_${nodes.length}';
      final top = 100 + 160 * row++;
      nodes.add(<String, Object?>{
        'nodeId': id,
        'className': field
            ? 'android.widget.EditText'
            : (button ? 'android.widget.Button' : 'android.view.View'),
        'text': text,
        'clickable': button || field,
        'editable': field,
        'bounds': <String, int>{
          'left': 40,
          'top': top,
          'right': 1040,
          'bottom': top + 140,
        },
      });
      return id;
    }

    void button(String label, void Function() onTap) =>
        _taps[add(label, button: true)] = onTap;
    void field(String label) =>
        _fields[add(_values[label] ?? label, field: true)] = label;

    if (!_closed) {
      switch (_routes.last) {
        case 'login':
          add('BuggyShop Login');
          field('Email');
          field('Password');
          if (_error != null) add(_error);
          button('Login', () {
            if (_values['Email'] == 'test@buggyshop.in' &&
                _values['Password'] == 'Buggy1234') {
              _routes
                ..clear()
                ..add('shop');
            } else {
              _error = 'Invalid credentials';
            }
          });
          button('Create account', () => _routes.add('signup'));
        case 'signup':
          button('Back', _leave);
          add('Create account');
          field('Full name');
          field('Phone number');
          if (_status != null) add(_status);
          button('Continue', () {});
          button('Submit', () {
            final name = _values['Full name'] ?? '';
            submittedNames.add(name);
            _status = name.length > 60
                ? 'Name must be 60 characters or fewer.'
                : 'Account created!';
          });
        case 'shop':
          add('Shop');
          button('Cart', () {});
          button('Profile', () => _routes.add('profile'));
          button('Add', () {});
          button('Pay now', () {});
          button('Logout', () {});
        case 'profile':
          button('Back', _leave);
          add('Profile');
          add('City: null');
      }
    }

    return <String, Object?>{
      'packageName': _closed ? 'com.android.launcher' : package,
      'screenWidth': 1080,
      'screenHeight': 2400,
      'nodes': nodes,
    };
  }
}
