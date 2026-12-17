name = "serial"
version = "1.0.0"
vertex = "0.2"

deps {
    serial_derive {
        path = "./derive"
        optional = true
    }
}

defaultFeatures { "std" }

features {
    std {}
    derive { "serial_derive" }
    rc {}
}
