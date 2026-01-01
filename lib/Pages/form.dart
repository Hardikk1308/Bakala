import 'package:flutter/material.dart';
import 'package:saudi/cate/appdata.dart';
import 'package:saudi/check/feed.dart';
import 'package:saudi/check/cart.dart';
import 'package:saudi/cate/model.dart';

// void main() => runApp(MyApp());

// class MyApp extends StatelessWidget {
//   @override
//   Widget build(BuildContext context) {
//     return MaterialApp(
//       home: GroceryFormPage(),
//       debugShowCheckedModeBanner: false,
//     );
//   }
// }

class GroceryFormPage extends StatefulWidget {
  @override
  _GroceryFormPageState createState() => _GroceryFormPageState();
}

class _GroceryFormPageState extends State<GroceryFormPage> {
  final _formKey = GlobalKey<FormState>();

  String? governorate;
  String? requestType = "Immediate requests only";
  String? delivery = "free delivery";

  final List<String> governorates = ['Governorate A', 'Governorate B'];
  final List<String> requestTypes = ['Immediate requests only', 'Scheduled'];
  final List<String> deliveryOptions = ['free delivery', 'paid delivery'];

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: direction,
      child: Scaffold(
        backgroundColor: Colors.white, //drawer: Draww(),
        appBar: AppBar(
          backgroundColor: Colors.grey[200],
          surfaceTintColor: Colors.grey[200],
          title: Text(''),
          //leading: Icon(Icons.menu, color: Colors.black),
          actions: [
            GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => CartPage()),
                );
              },
              child: Stack(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(
                      left: 30.0,
                      bottom: 10,
                      top: 10,
                    ),
                    child: Icon(Icons.shopping_cart),
                  ),

                  if (cartIds.length != 0)
                    Positioned(
                      left: 20,
                      top: 0,
                      child: Container(
                        padding: EdgeInsets.symmetric(horizontal: 6),
                        decoration: BoxDecoration(
                          color: Colors.grey,
                          // shape: BoxShape.circle,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          "${cartIds.length}",
                          style: TextStyle(color: Colors.white, fontSize: 10),
                        ),
                      ),
                    ),
                  if (cartIds.length != 0)
                    Positioned(
                      left: 0,
                      bottom: 0,
                      child: Container(
                        padding: EdgeInsets.symmetric(horizontal: 6),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          // shape: BoxShape.circle,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          "${total.toStringAsFixed(3)}",
                          style: TextStyle(color: Colors.white, fontSize: 10),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // GestureDetector(
            //   onTap: () {
            //     Navigator.push(
            //       context,
            //       MaterialPageRoute(builder: (context) => CartPage()),
            //     );
            //   },
            //   child: Icon(Icons.shopping_cart, color: Colors.black),
            // ),
            SizedBox(width: 16),
            GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => ContactFormPage()),
                );
              },
              child: Icon(Icons.call, color: Colors.black),
            ),
            SizedBox(width: 16),
            GestureDetector(
              onTap: () {
                Navigator.pop(context);
              },
              child: Icon(Icons.arrow_forward, color: Colors.black),
            ),
            SizedBox(width: 8),
          ],
          elevation: 1,
        ),

        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Center(
                child: Text(
                  "Please fill out the application information",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              SizedBox(height: 16),

              _buildTextField("Grocery name in Arabic"),
              _buildTextField("Grocery name in English"),
              _buildTextField("Grocery address in arabic", error: true),
              _buildTextField("Grocery address in english", error: true),
              _buildTextField("Grocery description in arabic"),
              _buildTextField("Grocery description in english"),
              _buildTextField("Tax"),
              _buildTextField("Minimum order value"),
              _buildTextField("Phone number", prefixText: "965", error: true),

              SizedBox(height: 16),
              _buildDropdown("Governorate", governorates, governorate, (value) {
                setState(() => governorate = value);
              }),
              SizedBox(height: 12),
              _buildDropdown(
                "The type of requests",
                requestTypes,
                requestType,
                (value) {
                  setState(() => requestType = value);
                },
              ),
              SizedBox(height: 12),
              _buildDropdown("Delivery Service", deliveryOptions, delivery, (
                value,
              ) {
                setState(() => delivery = value);
              }),

              SizedBox(height: 20),
              _buildImagePicker("Grocery image"),
              SizedBox(height: 10),
              _buildImagePicker("Advertising image"),

              SizedBox(height: 20),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.blue),
                onPressed: () {
                  if (_formKey.currentState!.validate()) {
                    // submit logic here
                  }
                },
                icon: Icon(Icons.send, color: Colors.white),
                label: Text(
                  "Send the request",
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextField(
    String hint, {
    bool error = false,
    String? prefixText,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: TextFormField(
        decoration: InputDecoration(
          hintText: hint,
          prefixText: prefixText,
          fillColor: error ? Colors.red.shade50 : Colors.grey.shade100,
          filled: true,
          border: OutlineInputBorder(),
        ),
        validator: (value) {
          if (error && (value == null || value.isEmpty)) {
            return 'Required field';
          }
          return null;
        },
      ),
    );
  }

  Widget _buildDropdown(
    String label,
    List<String> items,
    String? selectedValue,
    ValueChanged<String?> onChanged,
  ) {
    return DropdownButtonFormField<String>(
      value: selectedValue,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(),
        filled: true,
        fillColor: Colors.grey.shade100,
      ),
      items: items
          .map((item) => DropdownMenuItem(value: item, child: Text(item)))
          .toList(),
      onChanged: onChanged,
    );
  }

  Widget _buildImagePicker(String label) {
    return GestureDetector(
      onTap: () {
        // image picker logic
      },
      child: Container(
        height: 100,
        decoration: BoxDecoration(
          border: Border.all(color: Colors.blue),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(
          child: Text(label, style: TextStyle(color: Colors.blue)),
        ),
      ),
    );
  }
}
