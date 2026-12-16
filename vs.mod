module serial
version 1.0.0
vertex 0.2

feature std default
feature derive = serial_derive
feature rc

require serial_derive path ./derive optional
