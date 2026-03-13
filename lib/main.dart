import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

const Color kDarkBlue = Color(0xFF0D47A1);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp();
  } catch (error) {
    // Keeps prototype app running even when Firebase config is not ready yet.
    debugPrint('Firebase init skipped: $error');
  }

  runApp(const SmartClassApp());
}

class SmartClassApp extends StatelessWidget {
  const SmartClassApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Smart Class Check-in App',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: kDarkBlue),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Smart Class Dashboard'),
        backgroundColor: kDarkBlue,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: Column(
              children: [
                const Spacer(),
                const Icon(
                  Icons.school,
                  size: 110,
                  color: kDarkBlue,
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.login),
                    label: const Text('Check-in (Before Class)'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (context) => const CheckInScreen(),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.logout),
                    label: const Text('Finish Class (After Class)'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (context) => const FinishClassScreen(),
                        ),
                      );
                    },
                  ),
                ),
                const Spacer(),
                Text(
                  'MVP Version 1.0',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class CheckInScreen extends StatefulWidget {
  const CheckInScreen({super.key});

  @override
  State<CheckInScreen> createState() => _CheckInScreenState();
}

class _CheckInScreenState extends State<CheckInScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _previousTopicController = TextEditingController();
  final TextEditingController _expectedTopicController = TextEditingController();

  String _locationText = 'Location not retrieved yet';
  String? _qrCode;
  double? _latitude;
  double? _longitude;
  double _mood = 3;

  String _moodLabel(int score) {
    switch (score) {
      case 1:
        return '😡 Very negative';
      case 2:
        return '🙁 Negative';
      case 3:
        return '😐 Neutral';
      case 4:
        return '🙂 Positive';
      case 5:
        return '😄 Very positive';
      default:
        return '😐 Neutral';
    }
  }

  @override
  void dispose() {
    _previousTopicController.dispose();
    _expectedTopicController.dispose();
    super.dispose();
  }

  Future<void> _getGpsLocation() async {
    final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      setState(() {
        _locationText = 'Location services are disabled.';
      });
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      setState(() {
        _locationText = 'Location permission was denied.';
      });
      return;
    }

    final Position position = await Geolocator.getCurrentPosition();

    setState(() {
      _latitude = position.latitude;
      _longitude = position.longitude;
      _locationText =
          'Lat: ${position.latitude.toStringAsFixed(6)}, Lng: ${position.longitude.toStringAsFixed(6)}';
    });
  }

  Future<void> _scanQrCode() async {
    final String? value = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Scan QR Code'),
          content: SizedBox(
            width: 280,
            height: 280,
            child: MobileScanner(
              onDetect: (capture) {
                final String? code = capture.barcodes.isNotEmpty
                    ? capture.barcodes.first.rawValue
                    : null;
                if (code != null && code.isNotEmpty) {
                  Navigator.of(dialogContext).pop(code);
                }
              },
            ),
          ),
        );
      },
    );

    if (!mounted || value == null) {
      return;
    }

    setState(() {
      _qrCode = value;
    });
  }

  void _mockScan() {
    setState(() {
      _qrCode = 'MOBILE_DEV_101';
    });
  }

  Future<void> _submitCheckIn() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_latitude == null || _longitude == null || _qrCode == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please complete GPS and QR verification first.'),
        ),
      );
      return;
    }

    if (Firebase.apps.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Firebase is not configured yet. Run flutterfire configure first.'),
        ),
      );
      return;
    }

    final Map<String, dynamic> payload = <String, dynamic>{
      'timestamp': FieldValue.serverTimestamp(),
      'latitude': _latitude,
      'longitude': _longitude,
      'qrCode': _qrCode,
      'previousTopic': _previousTopicController.text.trim(),
      'expectedTopic': _expectedTopicController.text.trim(),
      'mood': _mood.round(),
    };

    try {
      await FirebaseFirestore.instance.collection('check_ins').add(payload);
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to submit check-in: $error')),
      );
      return;
    }

    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Check-in submitted to Firestore successfully.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Check-in: Reflection'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Verification',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: _getGpsLocation,
                        icon: const Icon(Icons.location_on),
                        label: const Text('Get GPS Location'),
                      ),
                      const SizedBox(height: 8),
                      Text(_locationText),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _scanQrCode,
                              icon: const Icon(Icons.qr_code_scanner),
                              label: const Text('Scan QR Code'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _mockScan,
                              icon: const Icon(Icons.bug_report),
                              label: const Text('Mock Scan'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text('Result: ${_qrCode ?? 'QR code not scanned yet'}'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Pre-class Reflection',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _previousTopicController,
                        decoration: const InputDecoration(
                          labelText: 'What topic was covered last class?',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter the previous class topic.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _expectedTopicController,
                        decoration: const InputDecoration(
                          labelText: 'What do you expect to learn today?',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter your expected topic.';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'How is your mood before class?',
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Score ${_mood.round()} - ${_moodLabel(_mood.round())}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Slider(
                        value: _mood,
                        min: 1,
                        max: 5,
                        divisions: 4,
                        label: _moodLabel(_mood.round()),
                        onChanged: (value) {
                          setState(() {
                            _mood = value;
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: _submitCheckIn,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Submit Check-in'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FinishClassScreen extends StatefulWidget {
  const FinishClassScreen({super.key});

  @override
  State<FinishClassScreen> createState() => _FinishClassScreenState();
}

class _FinishClassScreenState extends State<FinishClassScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _learnedTodayController = TextEditingController();
  final TextEditingController _feedbackController = TextEditingController();

  String _locationText = 'Location not retrieved yet';
  String? _qrCode;
  double? _latitude;
  double? _longitude;

  @override
  void dispose() {
    _learnedTodayController.dispose();
    _feedbackController.dispose();
    super.dispose();
  }

  Future<void> _getGpsLocation() async {
    final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      setState(() {
        _locationText = 'Location services are disabled.';
      });
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      setState(() {
        _locationText = 'Location permission was denied.';
      });
      return;
    }

    final Position position = await Geolocator.getCurrentPosition();

    setState(() {
      _latitude = position.latitude;
      _longitude = position.longitude;
      _locationText =
          'Lat: ${position.latitude.toStringAsFixed(6)}, Lng: ${position.longitude.toStringAsFixed(6)}';
    });
  }

  Future<void> _scanQrCode() async {
    final String? value = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Scan QR Code'),
          content: SizedBox(
            width: 280,
            height: 280,
            child: MobileScanner(
              onDetect: (capture) {
                final String? code = capture.barcodes.isNotEmpty
                    ? capture.barcodes.first.rawValue
                    : null;
                if (code != null && code.isNotEmpty) {
                  Navigator.of(dialogContext).pop(code);
                }
              },
            ),
          ),
        );
      },
    );

    if (!mounted || value == null) {
      return;
    }

    setState(() {
      _qrCode = value;
    });
  }

  void _mockScan() {
    setState(() {
      _qrCode = 'MOBILE_DEV_101';
    });
  }

  Future<void> _submitCheckout() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_latitude == null || _longitude == null || _qrCode == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please complete GPS and QR verification first.'),
        ),
      );
      return;
    }

    if (Firebase.apps.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Firebase is not configured yet. Run flutterfire configure first.'),
        ),
      );
      return;
    }

    final Map<String, dynamic> payload = <String, dynamic>{
      'timestamp': FieldValue.serverTimestamp(),
      'latitude': _latitude,
      'longitude': _longitude,
      'qrCode': _qrCode,
      'learnedToday': _learnedTodayController.text.trim(),
      'feedback': _feedbackController.text.trim(),
    };

    try {
      await FirebaseFirestore.instance.collection('finish_records').add(payload);
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to submit checkout: $error')),
      );
      return;
    }

    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Checkout submitted to Firestore successfully.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Class Checkout'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Verification',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: _getGpsLocation,
                        icon: const Icon(Icons.location_on),
                        label: const Text('Get GPS Location'),
                      ),
                      const SizedBox(height: 8),
                      Text(_locationText),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _scanQrCode,
                              icon: const Icon(Icons.qr_code_scanner),
                              label: const Text('Scan QR Code'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _mockScan,
                              icon: const Icon(Icons.bug_report),
                              label: const Text('Mock Scan'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text('Result: ${_qrCode ?? 'QR code not scanned yet'}'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Post-class Reflection',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _learnedTodayController,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'What did you learn today?',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please describe what you learned.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _feedbackController,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Feedback about class/instructor',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please provide feedback.';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: _submitCheckout,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kDarkBlue,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Submit Checkout'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
