# Road Sign Detection Feature

## Overview
The road sign detection feature has been integrated into the Driver Emergency App to provide real-time road sign recognition using the rear camera during driving mode. This feature enhances driver safety by providing both visual and audio notifications when road signs are detected.

## Features

### Real-time Detection
- Uses the rear camera to continuously monitor for road signs
- Processes frames every 1 second for optimal performance
- Requires 75% confidence threshold for reliable detection
- Implements 3-second cooldown between detections to avoid spam

### Visual Notifications
- Animated slide-up notifications from the bottom of the screen
- Color-coded based on confidence level:
  - Green: 90%+ confidence
  - Blue: 75-89% confidence
  - Orange: 60-74% confidence
  - Red: Below 60% confidence
- Contextual icons based on sign type (stop, speed limit, warning, etc.)
- Auto-dismisses after 4 seconds or can be manually dismissed

### Voice Announcements
- Text-to-speech announcements for detected road signs
- Minimum 5-second interval between voice alerts
- Clear pronunciation of sign names

### Status Indicators
- "ROAD SIGNS" indicator when detection is active
- "DETECTING" badge on rear camera view
- Visual feedback for detection status

## Technical Implementation

### Services
- `RoadSignDetectionService`: Main detection logic and frame processing
- `RoadSignApiService`: API communication with ML model server
- `SettingsService`: Configuration management for API endpoints

### Models
- `PredictionResponse`: Response structure from ML API
- `Prediction`: Individual prediction with confidence and class info

### Widgets
- `RoadSignNotification`: Animated notification widget

## API Integration

### Server Requirements
The feature requires a running ML model server with the following endpoints:
- `GET /api/health`: Health check and model status
- `POST /api/predict_webcam`: Real-time prediction from base64 image

### Default Configuration
- Default API URL: `http://10.0.2.2:5000` (Android emulator)
- Configurable through `SettingsService`
- Automatic fallback handling

## Usage

### Automatic Activation
Road sign detection automatically starts when:
1. User enters driving mode
2. Rear camera is successfully initialized
3. API server is available and healthy

### Manual Control
- Detection starts/stops with driving mode
- No separate user controls needed
- Integrated with existing camera toggle functionality

### Performance Considerations
- Processes 1 frame per second to balance accuracy and performance
- Temporary file cleanup after each frame processing
- Graceful handling of API failures
- Memory-efficient frame capture and processing

## Integration Points

### Home Screen Integration
- Seamlessly integrated into existing driving mode
- Works alongside other safety features:
  - Driver monitoring
  - Crash detection
  - Flood detection
  - Audio recording

### Voice System Integration
- Uses existing TTS system
- Respects voice alert cooldown periods
- Prioritizes safety alerts

### Camera System Integration
- Uses existing WebRTC rear camera stream
- No interference with driver monitoring (front camera)
- Efficient frame capture without affecting video quality

## Error Handling
- Graceful API failure handling
- Automatic retry mechanisms
- User-friendly error messages
- Fallback to basic functionality when API unavailable

## Future Enhancements
- Offline detection capabilities
- Custom confidence thresholds
- Sign-specific actions (e.g., speed limit warnings)
- Detection history and analytics
- Multi-language support for voice announcements 