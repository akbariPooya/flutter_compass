part of 'smooth_compass.dart';

class _Compass {
  double _azimuth = 0.0;
  double azimuthFix = 0.0;

  AccelerometerEvent? _lastAccelerometerEvent;
  MagnetometerEvent? _lastMagnetometerEvent;

  StreamSubscription<AccelerometerEvent>? _accelerometerSubscription;
  StreamSubscription<MagnetometerEvent>? _magnetometerSubscription;

  final List<_CompassStreamSubscription> _updatesSubscriptions = [];

  final List<StreamController<CompassModel>> _activeControllers = [];

  final StreamController<double> _internalUpdateController =
      StreamController<double>.broadcast();

  bool _sensorFailed = false;

  /// Starts the compass updates.
  Stream<CompassModel> compassUpdates(Duration interval, double azimuthFix) {
    this.azimuthFix = azimuthFix;

    StreamController<CompassModel>? compassStreamController;
    _CompassStreamSubscription? compassStreamSubscription;

    final StreamSubscription<double> compassSubscription =
        _internalUpdateController.stream.listen((value) {
      final DateTime instant = DateTime.now();

      final int difference = instant
          .difference(compassStreamSubscription!.lastUpdated!)
          .inMicroseconds;

      if (difference < interval.inMicroseconds) {
        return;
      }

      compassStreamSubscription.lastUpdated = instant;
      compassStreamController!.add(getCompassValues(value));
    });

    compassSubscription.onDone(() {
      _updatesSubscriptions.remove(compassStreamSubscription);
    });

    compassStreamSubscription = _CompassStreamSubscription(compassSubscription);
    _updatesSubscriptions.add(compassStreamSubscription);

    compassStreamController = StreamController<CompassModel>.broadcast(
      onListen: () {
        if (_sensorStarted()) return;
        _startSensor();
      },
      onCancel: () {
        _activeControllers.remove(compassStreamController);
        compassStreamSubscription!.subscription.cancel();
        _updatesSubscriptions.remove(compassStreamSubscription);

        if (_updatesSubscriptions.isEmpty) {
          _stopSensor();
        }
      },
    );
    _activeControllers.add(compassStreamController);

    return compassStreamController.stream;
  }

  /// sensors_plus does not expose a direct sensor availability API.
  /// So we return true and handle stream errors at runtime.
  static Future<bool> get isCompassAvailable async {
    return true;
  }

  /// Starts accelerometer and magnetometer updates.
  void _startSensor() async {
    final bool isAvailable = await isCompassAvailable;

    if (!isAvailable || _updatesSubscriptions.isEmpty || _sensorStarted()) {
      return;
    }

    _startCompassSensors();
  }

  void _startCompassSensors() {
    _sensorFailed = false;

    _accelerometerSubscription = accelerometerEventStream(
      samplingPeriod: SensorInterval.uiInterval,
    ).listen(
      (AccelerometerEvent event) {
        _lastAccelerometerEvent = event;
        _tryComputeAzimuth();
      },
      onError: _failSensors,
      cancelOnError: false,
    );

    _magnetometerSubscription = magnetometerEventStream(
      samplingPeriod: SensorInterval.uiInterval,
    ).listen(
      (MagnetometerEvent event) {
        _lastMagnetometerEvent = event;
        _tryComputeAzimuth();
      },
      onError: _failSensors,
      cancelOnError: false,
    );
  }

  void _failSensors(Object error, StackTrace stackTrace) {
    if (_sensorFailed) return;
    _sensorFailed = true;
    _stopSensor();

    for (final StreamController<CompassModel> controller
        in List<StreamController<CompassModel>>.from(_activeControllers)) {
      if (controller.isClosed) continue;
      controller.addError(error, stackTrace);
    }
  }

  /// Checks if the sensors have been started.
  bool _sensorStarted() {
    return _accelerometerSubscription != null ||
        _magnetometerSubscription != null;
  }

  /// Stops all sensor updates.
  void _stopSensor() {
    _accelerometerSubscription?.cancel();
    _magnetometerSubscription?.cancel();

    _accelerometerSubscription = null;
    _magnetometerSubscription = null;

    _lastAccelerometerEvent = null;
    _lastMagnetometerEvent = null;
  }

  void _tryComputeAzimuth() {
    final AccelerometerEvent? accelerometer = _lastAccelerometerEvent;
    final MagnetometerEvent? magnetometer = _lastMagnetometerEvent;

    if (accelerometer == null || magnetometer == null) {
      return;
    }

    final double? azimuth = _computeAzimuthFromAccelerometerAndMagnetometer(
      accelerometer,
      magnetometer,
    );

    if (azimuth == null || azimuth.isNaN || azimuth.isInfinite) {
      return;
    }

    _azimuth = (azimuth + azimuthFix + 360) % 360;
    _internalUpdateController.add(_azimuth);
  }

  /// Computes tilt-compensated azimuth from accelerometer and magnetometer.
  ///
  /// The result is in degrees:
  /// 0   -> North
  /// 90  -> East
  /// 180 -> South
  /// 270 -> West
  double? _computeAzimuthFromAccelerometerAndMagnetometer(
    AccelerometerEvent accelerometer,
    MagnetometerEvent magnetometer,
  ) {
    return computeAzimuth(
      accelerometer.x,
      accelerometer.y,
      accelerometer.z,
      magnetometer.x,
      magnetometer.y,
      magnetometer.z,
    );
  }

  void dispose() {
    _stopSensor();

    for (final subscription in List<_CompassStreamSubscription>.from(
      _updatesSubscriptions,
    )) {
      subscription.subscription.cancel();
    }

    _updatesSubscriptions.clear();
    _internalUpdateController.close();
  }
}

/// Class that represents a subscription to the stream of compass updates.
class _CompassStreamSubscription {
  /// Subscription to the stream of the compass.
  StreamSubscription subscription;

  /// Date of the last update.
  DateTime? lastUpdated;

  _CompassStreamSubscription(this.subscription) {
    lastUpdated = DateTime.now();
  }
}
