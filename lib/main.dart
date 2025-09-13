import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:io' show Platform;
import 'package:permission_handler/permission_handler.dart';
import 'package:vector_math/vector_math_64.dart' as vm;

// iOS imports
import 'package:arkit_plugin/arkit_plugin.dart' as arkit;

// Android imports
import 'package:arcore_flutter_plugin/arcore_flutter_plugin.dart' as arcore;

void main() {
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AR Spatial Markers',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        useMaterial3: true,
      ),
      home: ARMarkersScreen(),
    );
  }
}

class ARMarkersScreen extends StatefulWidget {
  @override
  _ARMarkersScreenState createState() => _ARMarkersScreenState();
}

class _ARMarkersScreenState extends State<ARMarkersScreen> with WidgetsBindingObserver {
  bool _arSupported = false;
  bool _permissionGranted = false;
  List<ARMarker> _markers = [];
  int _markerCounter = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkARSupport();
    _requestCameraPermission();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Check permissions again when app is resumed (user might have changed settings)
      _requestCameraPermission();
    }
  }

  Future<void> _checkARSupport() async {
    bool supported = false;

    try {
      if (Platform.isIOS) {
        // For iOS, we'll assume support if the device can run the app
        supported = true;
      } else if (Platform.isAndroid) {
        supported = await arcore.ArCoreController.checkArCoreAvailability();
      }
    } catch (e) {
      supported = false;
    }

    setState(() {
      _arSupported = supported;
    });
  }

  Future<void> _requestCameraPermission() async {
    try {
      // First check current permission status
      PermissionStatus status = await Permission.camera.status;
      print('Initial camera permission status: $status');

      if (status == PermissionStatus.denied) {
        // Request permission
        print('Requesting camera permission...');
        status = await Permission.camera.request();
        print('Permission request result: $status');
      }

      if (status == PermissionStatus.permanentlyDenied) {
        // Permission permanently denied, show dialog to open settings
        print('Camera permission permanently denied');
        _showPermissionDeniedDialog();
        return;
      }


      print('Setting permission granted: ${status.isGranted}');
      setState(() {
        _permissionGranted = status.isGranted;
      });

      // If still not granted, show instructions
      if (!status.isGranted) {
        _showPermissionInstructions();
      }
    } catch (e) {
      print('Error requesting camera permission: $e');
      setState(() {
        _permissionGranted = false;
      });
      _showPermissionInstructions();
    }
  }

  void _showPermissionDeniedDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Camera Permission Required'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('This app needs camera access to use AR features.'),
            SizedBox(height: 12),
            if (Platform.isIOS) ...[
              Text('To enable camera access:'),
              SizedBox(height: 8),
              Text('1. Go to Settings → Privacy & Security → Camera'),
              Text('2. Find "My App" and toggle it ON'),
              Text('3. Return to this app'),
            ] else ...[
              Text('Please enable camera permission in your device settings.'),
            ]
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              openAppSettings();
            },
            child: Text('Open Settings'),
          ),
        ],
      ),
    );
  }

  void _showPermissionInstructions() {
    if (!mounted) return;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Camera Access Needed'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('AR features require camera access.'),
            SizedBox(height: 16),
            if (Platform.isIOS) ...[
              Text('If the permission dialog didn\'t appear:'),
              SizedBox(height: 8),
              Text('1. Delete and reinstall the app', style: TextStyle(fontWeight: FontWeight.bold)),
              Text('2. Or manually enable in Settings:'),
              Text('   • Settings → Privacy & Security → Camera'),
              Text('   • Find "My App" and toggle ON'),
            ] else ...[
              Text('Please grant camera permission when prompted, or enable it manually in Settings → Apps → My App → Permissions.'),
            ]
          ],
        ),
        actions: [
          if (Platform.isIOS)
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _showDeleteAppInstructions();
              },
              child: Text('How to Delete App'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              openAppSettings();
            },
            child: Text('Open Settings'),
          ),
        ],
      ),
    );
  }

  void _showDeleteAppInstructions() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Reset App Permissions'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('To reset camera permissions:'),
            SizedBox(height: 12),
            Text('1. Press and hold the app icon on your home screen'),
            Text('2. Tap "Remove App"'),
            Text('3. Tap "Delete App"'),
            Text('4. Reinstall from App Store'),
            SizedBox(height: 12),
            Text('The camera permission dialog will appear again when you first open the app.'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Got it'),
          ),
        ],
      ),
    );
  }

  Future<void> _forceRequestPermission() async {
    try {
      print('Force requesting camera permission...');

      // Reset state first
      setState(() {
        _permissionGranted = false;
      });

      // Try requesting permission multiple times for iOS
      PermissionStatus status = await Permission.camera.request();
      print('Force request result: $status');

      if (status == PermissionStatus.denied) {
        // Wait a bit and try again
        await Future.delayed(Duration(milliseconds: 500));
        status = await Permission.camera.request();
        print('Force request retry result: $status');
      }

      setState(() {
        _permissionGranted = status.isGranted;
      });

      if (status.isGranted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Camera permission granted!'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        _showPermissionInstructions();
      }
    } catch (e) {
      print('Error in force request: $e');
      _showPermissionInstructions();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_arSupported) {
      return _buildErrorScreen("AR not supported on this device");
    }

    if (!_permissionGranted) {
      return _buildErrorScreen("Camera permission required");
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('AR Spatial Markers'),
        backgroundColor: Colors.black87,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: Icon(Icons.clear_all),
            onPressed: _clearAllMarkers,
            tooltip: 'Clear All Markers',
          ),
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                '${_markers.length}',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          // AR View
          if (Platform.isIOS) _buildARKitView(),
          if (Platform.isAndroid) _buildARCoreView(),

          // UI Overlay
          _buildUIOverlay(),
        ],
      ),
    );
  }

  Widget _buildErrorScreen(String message) {
    final isPermissionError = message.contains("permission");

    return Scaffold(
      appBar: AppBar(title: Text('AR Markers')),
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isPermissionError ? Icons.camera_alt : Icons.error_outline,
                size: 64,
                color: isPermissionError ? Colors.orange : Colors.red
              ),
              SizedBox(height: 16),
              Text(
                message,
                style: TextStyle(fontSize: 18),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 24),
              if (isPermissionError) ...[
                ElevatedButton.icon(
                  onPressed: _requestCameraPermission,
                  icon: Icon(Icons.camera_alt),
                  label: Text('Grant Camera Permission'),
                  style: ElevatedButton.styleFrom(
                    padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  ),
                ),
                SizedBox(height: 8),
                if (Platform.isIOS) ...[
                  ElevatedButton.icon(
                    onPressed: _forceRequestPermission,
                    icon: Icon(Icons.refresh),
                    label: Text('Force Request Permission'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    ),
                  ),
                  SizedBox(height: 8),
                ],
                TextButton.icon(
                  onPressed: () => openAppSettings(),
                  icon: Icon(Icons.settings),
                  label: Text('Open App Settings'),
                ),
                if (Platform.isIOS) ...[
                  TextButton.icon(
                    onPressed: _showDeleteAppInstructions,
                    icon: Icon(Icons.delete_outline),
                    label: Text('Reset App (Delete & Reinstall)'),
                  ),
                ],
              ] else ...[
                ElevatedButton(
                  onPressed: _checkARSupport,
                  child: Text('Check AR Support Again'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildARKitView() {
    return arkit.ARKitSceneView(
      onARKitViewCreated: (arkit.ARKitController controller) {
        _onARKitViewCreated(controller);
      },
      enableTapRecognizer: true,
    );
  }

  void _onARKitViewCreated(arkit.ARKitController controller) {
    controller.onNodeTap = (List<String> nodeNames) {
      // Handle marker tap - could be used to delete or edit markers
      if (nodeNames.isNotEmpty) {
        _showMarkerOptions(nodeNames.first);
      }
    };

    // Add tap gesture for placing markers
    controller.onARTap = (hits) {
      if (hits.isNotEmpty) {
        final transform = hits.first.worldTransform;
        _addMarkerAtPosition(
          vm.Vector4(transform.getColumn(3).x, transform.getColumn(3).y, transform.getColumn(3).z, 1.0),
          controller,
        );
      }
    };
  }

  Widget _buildARCoreView() {
    return arcore.ArCoreView(
      onArCoreViewCreated: (arcore.ArCoreController controller) {
        _onARCoreViewCreated(controller);
      },
      enableTapRecognizer: true,
    );
  }

  void _onARCoreViewCreated(arcore.ArCoreController controller) {
    controller.onNodeTap = (name) {
      _showMarkerOptions(name);
    };

    controller.onPlaneTap = (List<arcore.ArCoreHitTestResult> hits) {
      if (hits.isNotEmpty) {
        _addARCoreMarkerAtPosition(hits.first, controller);
      }
    };
  }

  void _addMarkerAtPosition(vm.Vector4 position, arkit.ARKitController controller) {
    _markerCounter++;
    final markerName = 'marker_$_markerCounter';

    // Create a sphere marker with material
    final material = arkit.ARKitMaterial(
      diffuse: arkit.ARKitMaterialProperty.color(Colors.red),
      emission: arkit.ARKitMaterialProperty.color(Colors.red.withOpacity(0.3)),
    );
    final sphere = arkit.ARKitSphere(
      radius: 0.02,
      materials: [material],
    );

    final node = arkit.ARKitNode(
      name: markerName,
      geometry: sphere,
      position: vm.Vector3(position.x, position.y, position.z),
    );

    controller.add(node);

    setState(() {
      _markers.add(ARMarker(
        id: markerName,
        position: vm.Vector3(position.x, position.y, position.z),
        timestamp: DateTime.now(),
      ));
    });

    _showMarkerPlacedFeedback();
  }

  void _addARCoreMarkerAtPosition(
    arcore.ArCoreHitTestResult hit,
    arcore.ArCoreController controller
  ) {
    _markerCounter++;
    final markerName = 'marker_$_markerCounter';

    final material = arcore.ArCoreMaterial(color: Colors.red);
    final sphere = arcore.ArCoreSphere(radius: 0.02, materials: [material]);

    final node = arcore.ArCoreNode(
      name: markerName,
      shape: sphere,
      position: hit.pose.translation,
    );

    controller.addArCoreNode(node);

    setState(() {
      _markers.add(ARMarker(
        id: markerName,
        position: vm.Vector3(
          hit.pose.translation.x,
          hit.pose.translation.y,
          hit.pose.translation.z,
        ),
        timestamp: DateTime.now(),
      ));
    });

    _showMarkerPlacedFeedback();
  }

  Widget _buildUIOverlay() {
    return Positioned.fill(
      child: Column(
        children: [
          // Instructions at top
          Container(
            margin: EdgeInsets.all(16),
            padding: EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.7),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Tap on surfaces to place markers',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ),

          Spacer(),

          // Bottom controls
          Container(
            margin: EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildControlButton(
                  icon: Icons.add_location,
                  label: 'Add Marker',
                  onPressed: () {
                    _showAddMarkerHelp();
                  },
                ),
                _buildControlButton(
                  icon: Icons.list,
                  label: 'View List',
                  onPressed: _showMarkersList,
                ),
                _buildControlButton(
                  icon: Icons.settings,
                  label: 'Settings',
                  onPressed: _showSettings,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.7),
        borderRadius: BorderRadius.circular(25),
      ),
      child: TextButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, color: Colors.white),
        label: Text(
          label,
          style: TextStyle(color: Colors.white, fontSize: 12),
        ),
        style: TextButton.styleFrom(
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        ),
      ),
    );
  }

  void _showMarkerPlacedFeedback() {
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Marker placed! Total: ${_markers.length}'),
        duration: Duration(seconds: 1),
        backgroundColor: Colors.green,
      ),
    );
  }

  void _showMarkerOptions(String markerId) {
    showModalBottomSheet(
      context: context,
      builder: (context) => Container(
        padding: EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Marker: $markerId',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            SizedBox(height: 16),
            ListTile(
              leading: Icon(Icons.info),
              title: Text('View Details'),
              onTap: () {
                Navigator.pop(context);
                _showMarkerDetails(markerId);
              },
            ),
            ListTile(
              leading: Icon(Icons.delete, color: Colors.red),
              title: Text('Delete Marker'),
              onTap: () {
                Navigator.pop(context);
                _deleteMarker(markerId);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showMarkerDetails(String markerId) {
    final marker = _markers.firstWhere((m) => m.id == markerId);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Marker Details'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('ID: ${marker.id}'),
            Text('Position: ${marker.position.x.toStringAsFixed(3)}, ${marker.position.y.toStringAsFixed(3)}, ${marker.position.z.toStringAsFixed(3)}'),
            Text('Created: ${marker.timestamp.toString().split('.')[0]}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Close'),
          ),
        ],
      ),
    );
  }

  void _deleteMarker(String markerId) {
    setState(() {
      _markers.removeWhere((marker) => marker.id == markerId);
    });

    // Remove from AR scene would need controller reference
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Marker deleted'),
        backgroundColor: Colors.orange,
      ),
    );
  }

  void _clearAllMarkers() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Clear All Markers'),
        content: Text('Are you sure you want to remove all ${_markers.length} markers?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                _markers.clear();
                _markerCounter = 0;
              });
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('All markers cleared'),
                  backgroundColor: Colors.red,
                ),
              );
            },
            child: Text('Clear All', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showMarkersList() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        builder: (context, scrollController) => Container(
          padding: EdgeInsets.all(16),
          child: Column(
            children: [
              Text(
                'Markers (${_markers.length})',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              SizedBox(height: 16),
              Expanded(
                child: ListView.builder(
                  controller: scrollController,
                  itemCount: _markers.length,
                  itemBuilder: (context, index) {
                    final marker = _markers[index];
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.red,
                          child: Text('${index + 1}'),
                        ),
                        title: Text(marker.id),
                        subtitle: Text(
                          'X: ${marker.position.x.toStringAsFixed(2)}, '
                          'Y: ${marker.position.y.toStringAsFixed(2)}, '
                          'Z: ${marker.position.z.toStringAsFixed(2)}'
                        ),
                        trailing: IconButton(
                          icon: Icon(Icons.delete, color: Colors.red),
                          onPressed: () => _deleteMarker(marker.id),
                        ),
                        onTap: () => _showMarkerDetails(marker.id),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAddMarkerHelp() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('How to Add Markers'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('1. Point your camera at a surface'),
            SizedBox(height: 8),
            Text('2. Tap on the surface where you want to place a marker'),
            SizedBox(height: 8),
            Text('3. A red sphere will appear at that location'),
            SizedBox(height: 8),
            Text('4. The marker will stay in place as you move around'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Got it'),
          ),
        ],
      ),
    );
  }

  void _showSettings() {
    showModalBottomSheet(
      context: context,
      builder: (context) => Container(
        padding: EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Settings',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            SizedBox(height: 16),
            ListTile(
              leading: Icon(Icons.palette),
              title: Text('Marker Color'),
              subtitle: Text('Red'),
              onTap: () {
                // Could implement color picker
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: Icon(Icons.info),
              title: Text('About'),
              onTap: () {
                Navigator.pop(context);
                _showAbout();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showAbout() {
    showAboutDialog(
      context: context,
      applicationName: 'AR Spatial Markers',
      applicationVersion: '1.0.0',
      children: [
        Text('Place persistent markers in 3D space using AR technology.'),
        SizedBox(height: 8),
        Text('Markers stay in place as you move around and can be revisited.'),
      ],
    );
  }
}

// Data models
class ARMarker {
  final String id;
  final vm.Vector3 position;
  final DateTime timestamp;

  ARMarker({
    required this.id,
    required this.position,
    required this.timestamp,
  });
}
