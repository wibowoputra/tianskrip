// src/screens/DashboardScreen.js
import React from 'react';
import { View, Text, Image, FlatList } from 'react-native';

const DashboardScreen = () => {
  const orders = [
    { id: '1', status: 'Pending' },
    { id: '2', status: 'Prepared' },
    // ...
  ];

  return (
    <View style={{ flex: 1, padding: 20 }}>
      <Image source={require('./path/to/profile.png')} style={{ width: 100, height: 100, borderRadius: 50 }} />
      <Text style={{ fontSize: 24, marginBottom: 20 }}>Restaurant Name</Text>
      <View style={{ borderWidth: 1, padding: 10 }}>
        <Text>Order History:</Text>
        <FlatList
          data={orders}
          keyExtractor={(item) => item.id}
          renderItem={({ item }) => (
            <Text>{item.id} - {item.status}</Text>
          )}
        />
      </View>
      <Button title="Manage Menu" onPress={() => {}} />
    </View>
  );
};

export default DashboardScreen;