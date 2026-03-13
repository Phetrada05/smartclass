import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class FinishClassScreen extends StatefulWidget {
  const FinishClassScreen({super.key});

  @override
  State<FinishClassScreen> createState() => _FinishClassScreenState();
}

class _FinishClassScreenState extends State<FinishClassScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _learnedTodayController = TextEditingController();
  final TextEditingController _feedbackController = TextEditingController();

  String? _qrCode;
  double? _latitude;
  double? _longitude;

  Map<String, dynamic>? _savedFinishClassData;

  @override
  void dispose() {
    _learnedTodayController.dispose();
    _feedbackController.dispose();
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

  void _submitFinishClass() {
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

    final Map<String, dynamic> finishClassData = {
      'timestamp': DateTime.now().toIso8601String(),
      'latitude': _latitude,
      'longitude': _longitude,
      'qrCode': _qrCode,
      'learnedToday': _learnedTodayController.text.trim(),
      'feedback': _feedbackController.text.trim(),
    };

    setState(() {
      _savedFinishClassData = finishClassData;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Finish class data submitted successfully.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Finish Class'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _learnedTodayController,
                decoration: const InputDecoration(
                  labelText: 'What did you learn today?',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter what you learned today.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _feedbackController,
                decoration: const InputDecoration(
                  labelText: 'Feedback about the class or instructor',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter your feedback.';
                  }
                  return null;
                },
                minLines: 2,
                maxLines: 4,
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
                onPressed: _submitFinishClass,
                child: const Text('Submit'),
              ),
              if (_savedFinishClassData != null) ...[
                const SizedBox(height: 20),
                const Text(
                  'Saved Finish Class Data',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(_savedFinishClassData.toString()),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
