CREATE DATABASE IF NOT EXISTS RikkeiClinicDB;
USE RikkeiClinicDB;

CREATE TABLE Patients (
    patient_id INT PRIMARY KEY,
    full_name VARCHAR(100) NOT NULL,
    phone VARCHAR(15) UNIQUE NOT NULL,
    date_of_birth DATE
);

CREATE TABLE Employees (
    employee_id INT PRIMARY KEY,
    full_name VARCHAR(100) NOT NULL,
    position VARCHAR(50) NOT NULL,
    salary DECIMAL(18,2) NOT NULL
);

CREATE TABLE Departments (
    dept_id INT PRIMARY KEY,
    dept_name VARCHAR(100) NOT NULL
);

CREATE TABLE Beds (
    bed_id INT PRIMARY KEY,
    dept_id INT NOT NULL,
    patient_id INT DEFAULT NULL,
    FOREIGN KEY (dept_id) REFERENCES Departments(dept_id),
    FOREIGN KEY (patient_id) REFERENCES Patients(patient_id)
);

CREATE TABLE Appointments (
    appointment_id INT PRIMARY KEY,
    patient_id INT NOT NULL,
    doctor_id INT NOT NULL,
    appointment_date DATETIME NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'Pending',
    FOREIGN KEY (patient_id) REFERENCES Patients(patient_id),
    FOREIGN KEY (doctor_id) REFERENCES Employees(employee_id)
);

CREATE TABLE Inventory (
    item_id INT PRIMARY KEY,
    item_name VARCHAR(100) NOT NULL,
    stock_quantity INT NOT NULL DEFAULT 0
);

CREATE TABLE Medicines (
    medicine_id INT PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    price DECIMAL(18,2) NOT NULL,
    stock INT NOT NULL DEFAULT 0
);

CREATE TABLE Patient_Invoices (
    patient_id INT PRIMARY KEY,
    total_due DECIMAL(18,2) NOT NULL DEFAULT 0,
    last_updated DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (patient_id) REFERENCES Patients(patient_id)
);

CREATE TABLE Products (
    product_id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(150) NOT NULL,
    price DECIMAL(18,2) NOT NULL,
    stock INT NOT NULL DEFAULT 0
);

CREATE TABLE Services (
    service_id INT PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    price DECIMAL(18,2) NOT NULL
);

CREATE TABLE Wallets (
    patient_id INT PRIMARY KEY,
    balance DECIMAL(18,2) NOT NULL DEFAULT 0,
    status VARCHAR(20) NOT NULL DEFAULT 'Active',
    FOREIGN KEY (patient_id) REFERENCES Patients(patient_id)
);

CREATE TABLE Service_Usages (
    usage_id INT AUTO_INCREMENT PRIMARY KEY,
    patient_id INT NOT NULL,
    service_id INT NOT NULL,
    actual_price DECIMAL(18,2) DEFAULT 0,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (patient_id) REFERENCES Patients(patient_id),
    FOREIGN KEY (service_id) REFERENCES Services(service_id)
);

INSERT INTO Patients VALUES
(1, 'Nguyen Van An', '0901111222', '1990-05-15'),
(2, 'Tran Thi Binh', '0912222333', '1985-08-20'),
(3, 'Le Hoang Cuong', '0923333444', '2000-12-01');

INSERT INTO Employees VALUES
(101, 'Dr. Hoang Minh', 'Doctor', 20000.00),
(102, 'Dr. Lan Anh', 'Doctor', 25000.00),
(103, 'Nurse Thu Ha', 'Nurse', 12000.00);

INSERT INTO Departments VALUES
(1, 'Khoa Ngoai'), (2, 'Khoa Noi'), (3, 'Khoa ICU');

INSERT INTO Appointments (appointment_id, patient_id, doctor_id, appointment_date, status) VALUES
(104, 1, 101, '2026-06-10 08:30:00', 'Pending'),
(105, 2, 102, '2026-05-01 09:00:00', 'Completed'),
(106, 3, 101, '2026-05-02 10:00:00', 'Cancelled');

INSERT INTO Inventory (item_id, item_name, stock_quantity) VALUES
(10, 'Khau trang y te N95', 1000),
(11, 'Gang tay vo trung', 500);

INSERT INTO Patient_Invoices (patient_id, total_due) VALUES
(1, 1500000.00), (2, 0), (3, 0);

DELIMITER //

DROP PROCEDURE IF EXISTS CancelAppointment //
CREATE PROCEDURE CancelAppointment(IN p_appointment_id INT)
BEGIN
    DECLARE v_status VARCHAR(20);
    SELECT status INTO v_status FROM Appointments WHERE appointment_id = p_appointment_id;
    IF v_status IS NULL THEN
        SELECT 'Error: Not found' AS Message;
    ELSEIF v_status = 'Pending' THEN
        UPDATE Appointments SET status = 'Cancelled' WHERE appointment_id = p_appointment_id;
        SELECT 'Success' AS Message;
    ELSE
        SELECT CONCAT('Error: Status is ', v_status) AS Message;
    END IF;
END //

DROP PROCEDURE IF EXISTS AddInventory //
CREATE PROCEDURE AddInventory(IN p_item_id INT, IN p_quantity INT)
BEGIN
    IF p_quantity > 0 THEN
        UPDATE Inventory SET stock_quantity = stock_quantity + p_quantity WHERE item_id = p_item_id;
        SELECT 'Success' AS Message;
    ELSE
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Quantity must be > 0';
    END IF;
END //

DROP PROCEDURE IF EXISTS CalculateFinalInvoice //
CREATE PROCEDURE CalculateFinalInvoice(
    IN p_total_cost DECIMAL(18,2),
    IN p_patient_type VARCHAR(20),
    INOUT p_final_amount DECIMAL(18,2),
    OUT p_status_message VARCHAR(100)
)
BEGIN
    IF p_total_cost < 0 THEN
        SET p_final_amount = 0;
        SET p_status_message = 'Lỗi: Chi phí không hợp lệ';
    ELSE
        CASE p_patient_type
            WHEN 'BHYT' THEN SET p_final_amount = p_total_cost * 0.2;
            WHEN 'VIP' THEN SET p_final_amount = p_total_cost * 0.9;
            WHEN 'THUONG' THEN SET p_final_amount = p_total_cost;
            ELSE SET p_final_amount = p_total_cost;
        END CASE;
        SET p_status_message = 'Đã tính toán xong';
    END IF;
END //

DROP PROCEDURE IF EXISTS GetPatientDebt //
CREATE PROCEDURE GetPatientDebt(
    IN p_patient_id INT,
    IN p_phone VARCHAR(15),
    OUT p_total_debt DECIMAL(18,2),
    OUT p_status_message VARCHAR(100)
)
BEGIN
    SET p_total_debt = 0;
    IF p_patient_id IS NULL AND (p_phone IS NULL OR p_phone = '') THEN
        SET p_status_message = 'Lỗi: Vui lòng nhập ID hoặc Phone';
    ELSE
        SELECT i.total_due INTO p_total_debt
        FROM Patients p
        LEFT JOIN Patient_Invoices i ON p.patient_id = i.patient_id
        WHERE (p_patient_id IS NOT NULL AND p.patient_id = p_patient_id)
           OR (p_patient_id IS NULL AND p.phone = p_phone)
        LIMIT 1;
        IF p_total_debt IS NOT NULL THEN
            SET p_status_message = 'Thành công';
        ELSE
            SET p_total_debt = 0;
            SET p_status_message = 'Không tìm thấy';
        END IF;
    END IF;
END //

DELIMITER ;