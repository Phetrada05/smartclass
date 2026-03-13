import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class CheckInScreen extends StatefulWidget {
  const CheckInScreen({super.key});

  @override
  State<CheckInScreen> createState() => _CheckInScreenState();
}

class _CheckInScreenState extends State<CheckInScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _previousTopicController = TextEditingController();
  final TextEditingController _expectedTopicController = TextEditingController();

  int _mood = 3;
  String? _qrCode;
  double? _latitude;
  double? _longitude;

  Map<String, dynamic>? _savedCheckInData;

  @override
  void dispose() {
    _previousTopicController.dispose();
    _expectedTopicController.dispose();
    super.dispose();
  }

  Future<void> _scanQrCode() async {
    final String? scannedCode = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Scan QR Code'),
          content: SizedBox(
            width: 280,
            height: 280,
            child: MobileScanner(
              onDetect: (capture) {
                final Barcode? barcode =
                    capture.barcodes.isNotEmpty ? capture.barcodes.first : null;
                final String? value = barcode?.rawValue;

                if (value != null && value.isNotEmpty) {
                  Navigator.of(dialogContext).pop(value);
                }
              },
            ),
          ),
        );
      },
    );

    if (!mounted || scannedCode == null) {
      return;
    }

    setState(() {
      _qrCode = scannedCode;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('QR code scanned successfully.')),
    );
  }

  Future<void> _getGpsLocation() async {
    final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Location services are disabled.')),
      );
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Location permission was not granted.')),
      );
      return;
    }

    final Position position = await Geolocator.getCurrentPosition();

    if (!mounted) {
      return;
    }

    setState(() {
      _latitude = position.latitude;
      _longitude = position.longitude;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('GPS location captured.')),
    );
  }

  void _submitCheckIn() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_qrCode == null || _latitude == null || _longitude == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please scan QR code and get GPS location first.'),
        ),
      );
      return;
    }

    final Map<String, dynamic> checkInData = {
      'timestamp': DateTime.now().toIso8601String(),
      'latitude': _latitude,
      'longitude': _longitude,
      'qrCode': _qrCode,
      'previousTopic': _previousTopicController.text.trim(),
      'expectedTopic': _expectedTopicController.text.trim(),
      'mood': _mood,
    };

    setState(() {
      _savedCheckInData = checkInData;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Check-in saved successfully.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Check-in'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _previousTopicController,
                decoration: const InputDecoration(
                  labelText: 'Previous class topic',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter the previous topic.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _expectedTopicController,
                decoration: const InputDecoration(
                  labelText: 'Expected topic today',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter your expected topic.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                value: _mood,
                decoration: const InputDecoration(
                  labelText: 'Mood before class',
                  border: OutlineInputBorder(),
                ),
                items: List<DropdownMenuItem<int>>.generate(
                  5,
                  (index) => DropdownMenuItem<int>(
                    value: index + 1,
                    child: Text('${index + 1}'),
                  ),
                ),
                onChanged: (value) {
                  if (value == null) {
                    return;
                  }
                  setState(() {
                    _mood = value;
                  });
                },
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _scanQrCode,
                child: const Text('Scan QR Code'),
              ),
              const SizedBox(height: 8),
              Text('QR Code: ${_qrCode ?? 'Not scanned yet'}'),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: _getGpsLocation,
                child: const Text('Get GPS Location'),
              ),
              const SizedBox(height: 8),
              Text(
                _latitude == null || _longitude == null
                    ? 'Location: Not captured yet'
                    : 'Location: $_latitude, $_longitude',
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _submitCheckIn,
                child: const Text('Submit Check-in'),
              ),
              if (_savedCheckInData != null) ...[
                const SizedBox(height: 20),
                const Text(
                  'Saved Check-in Data',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(_savedCheckInData.toString()),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
