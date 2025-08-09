class Prediction {
  final int classId;
  final String className;
  final double confidence;

  Prediction({
    required this.classId,
    required this.className,
    required this.confidence,
  });

  factory Prediction.fromJson(Map<String, dynamic> json) {
    return Prediction(
      classId: json['class_id'] as int,
      className: json['class_name'] as String,
      confidence: json['confidence'] as double,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'class_id': classId,
      'class_name': className,
      'confidence': confidence,
    };
  }
}

class PredictionResponse {
  final bool success;
  final String? error;
  final List<Prediction> predictions;
  final bool hasPrediction;
  final Prediction? topPrediction;

  PredictionResponse({
    required this.success,
    this.error,
    required this.predictions,
    required this.hasPrediction,
    this.topPrediction,
  });

  factory PredictionResponse.fromJson(Map<String, dynamic> json) {
    final success = json['success'] as bool;
    final error = json['error'] as String?;
    
    final predictions = <Prediction>[];
    if (json['predictions'] != null) {
      for (final predJson in json['predictions'] as List) {
        predictions.add(Prediction.fromJson(predJson as Map<String, dynamic>));
      }
    }
    
    Prediction? topPrediction;
    if (json['top_prediction'] != null) {
      topPrediction = Prediction.fromJson(json['top_prediction'] as Map<String, dynamic>);
    }
    
    return PredictionResponse(
      success: success,
      error: error,
      predictions: predictions,
      hasPrediction: json['has_prediction'] as bool,
      topPrediction: topPrediction,
    );
  }

  factory PredictionResponse.error(String errorMessage) {
    return PredictionResponse(
      success: false,
      error: errorMessage,
      predictions: [],
      hasPrediction: false,
    );
  }
} 