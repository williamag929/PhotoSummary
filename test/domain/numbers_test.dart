import 'package:flutter_test/flutter_test.dart';
import 'package:service_visits/domain/numbers.dart';

void main() {
  void reads(String said, String digits) => test(said, () => expect(withDigits(said), digits));

  reads('Dieciocho por doce pies', '18 por 12 pies');
  reads('treinta y cuatro tornillos', '34 tornillos');
  reads('ciento veinticinco pies', '125 pies');
  reads('dos mil trescientos cincuenta y uno', '2351');
  reads('mil pies', '1000 pies');
  reads('twenty-four sheets', '24 sheets');
  reads('two hundred and fifty feet', '250 feet');
  reads('dos tres cajas', '2 3 cajas');
  reads('dos y tres', '2 y 3');
  reads('un drenaje y una caja', 'un drenaje y una caja');
  reads('dos pies y medio', '2.5 pies');
  reads('three and a half feet', '3.5 feet');
  reads('tres cuartos de pulgada', '3/4 de pulgada');
  reads('media pulgada', '1/2 pulgada');
  reads('Ya son 18 pies, todo bien.', 'Ya son 18 pies, todo bien.');
  reads('', '');
}
