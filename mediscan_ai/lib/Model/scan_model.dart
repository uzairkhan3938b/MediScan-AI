class ScanModel {

  String userId;
  String prediction;
  double confidence;
  String scanType;
  DateTime date;


  ScanModel({

    required this.userId,
    required this.prediction,
    required this.confidence,
    required this.scanType,
    required this.date,

  });


  Map<String,dynamic> toMap(){

    return {

      "userId":userId,
      "prediction":prediction,
      "confidence":confidence,
      "scanType":scanType,
      "date":date,

    };

  }

}