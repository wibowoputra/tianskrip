// src/screens/OrderScreen.js
import React, { useState } from 'react';
import { View, Text, Button, FlatList } from 'react-native';

const OrderScreen = () => {
  const [selectedItems, setSelectedItems] = useState([]);

  return (
    <View style={{ flex: 1, padding: 20 }}>
      <Text style={{ fontSize: 24, marginBottom: 20 }}>Select Items</Text>
      <FlatList
        data={menuItems} // Assume menuItems is defined elsewhere
        keyExtractor={(item) => item.id}
        renderItem={({ item }) => (
          <Button title={item.name} onPress={() => {}} />
        )}
      />
      <View style={{ marginTop: 20, borderWidth: 1, padding: 10 }}>
        <Text>Order Summary:</Text>
        <FlatList
          data={selectedItems}
          keyExtractor={(item) => item.id}
          renderItem={({ item }) => (
            <Text>{item.name} x {item.quantity} - ${item.price}</Text>
          )}
        />
      </View>
      <Button title="Place Order" onPress={() => {}} />
      <Button title="Cancel Order" onPress={() => {}} />
    </View>
  );
};

export default OrderScreen;