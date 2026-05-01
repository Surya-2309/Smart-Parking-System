# 🚗 Smart Car Parking Management System (FPGA)

## 📌 Overview
This project implements a hardware-based smart parking system using Verilog RTL on the ZedBoard (Zynq-7000 SoC).  
It automates vehicle entry, authentication, and parking slot management with real-time performance.

---

## 🎯 Features
- Password-based vehicle authentication  
- Gate control using FSM (Finite State Machine)  
- Real-time parking slot tracking (8 slots)  
- Vacancy calculation (total + row-wise)  
- Nearest free slot detection (priority encoder)  
- LED indicators for system status  
- VIO (Virtual Input/Output) debugging interface  
- Operates at 125 MHz  

---

## 🏗️ Project Structure
```
├── parking_system.v        # Core RTL logic  
├── parking_top.v           # Top-level wrapper  
├── tb_parking_system.v     # Testbench  
├── *.xdc                   # Constraints files  
├── README.md               # Documentation  
```

---

## ⚙️ Tools & Technologies
- Verilog HDL  
- Xilinx Vivado  
- Vivado Simulator (XSIM)  
- ZedBoard (Zynq-7000 FPGA)  

---

## 🔄 Design Flow
1. Write RTL in Verilog  
2. Simulate using testbench  
3. Synthesize in Vivado  
4. Apply constraints (.xdc)  
5. Implement (Place & Route)  
6. Generate bitstream  
7. Test on hardware using VIO  

---

## 🚦 Gate FSM States
- **IDLE** – Waiting for vehicle  
- **WAIT_PASS** – Waiting for password  
- **WRONG_PASS** – Incorrect password  
- **RIGHT_PASS** – Access granted  
- **STOP** – Obstruction detected  

---

## 📊 Performance
- ~50 LUTs used (very efficient)  
- < 1 cycle response time  
- >250 MHz capability (runs at 125 MHz)  
- Low power compared to microcontroller systems  

---

## 🧪 Simulation Results
Tested scenarios:
- Reset condition  
- Correct password  
- Wrong → correct password  
- Slot updates  
- Full parking condition  
- STOP state handling  

All test cases passed successfully.

---

## 🚀 How to Run

### Simulation
1. Open Vivado  
2. Add RTL and testbench files  
3. Run Behavioral Simulation  

### Hardware
1. Set `parking_top.v` as top module  
2. Add `.xdc` constraints  
3. Generate bitstream  
4. Program FPGA  
5. Use VIO for inputs and monitoring  

---

## ⚠️ Limitations
- Fixed to 8 parking slots  
- Uses simple 2-bit password  
- Requires JTAG (VIO) for monitoring  
- No switch debouncing  

---

## 🔮 Future Scope
- Scalable slot count  
- UART / web interface  
- RFID-based authentication  
- Multi-gate system  
- Display integration (OLED / 7-seg)  

---

## 👨‍💻 Authors
- G. Sri Surya  
- Aditya Kandpal  

---

## 📜 License
Academic use only.
