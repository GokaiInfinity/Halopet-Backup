
void main() {
  Map<String, Object?> doctor = {
    'name': 'Drh. Andi',
    'consultationArgs': {
      'pet_id': 2,
      'complaint': 'Sakit',
    }
  };
  
  final consultationArgs = doctor['consultationArgs'] as Map<String, dynamic>?;
  print('consultationArgs: ' + consultationArgs.toString());
  print('pet_id: ' + consultationArgs!['pet_id'].toString());
}
