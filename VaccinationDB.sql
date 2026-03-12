

CREATE DATABASE VaccinationDB;
GO
USE VaccinationDB;
GO

د

CREATE TABLE Patient (
    PatientID INT IDENTITY(1,1) PRIMARY KEY,
    FullName NVARCHAR(100) NOT NULL,
    Gender CHAR(1) CHECK(Gender IN ('M','F')),
    DateOfBirth DATE NOT NULL,
    Phone VARCHAR(15),
    Email NVARCHAR(100),
    Address NVARCHAR(200)
);
GO

CREATE TABLE Staff (
    StaffID INT IDENTITY(1,1) PRIMARY KEY,
    FullName NVARCHAR(100) NOT NULL,
    Role NVARCHAR(50),
    Email VARCHAR(100),
    Phone VARCHAR(15),
    HireDate DATE
);
GO

CREATE TABLE VaccinationCenter (
    CenterID INT IDENTITY(1,1) PRIMARY KEY,
    Name NVARCHAR(100),
    Location NVARCHAR(200),
    Phone VARCHAR(15)
);
GO

CREATE TABLE Vaccine (
    VaccineID INT IDENTITY(1,1) PRIMARY KEY,
    Name NVARCHAR(100),
    Manufacturer NVARCHAR(100),
    RequiredDoses INT,
    AgeGroup NVARCHAR(50)
);
GO

CREATE TABLE VaccineStock (
    StockID INT IDENTITY(1,1) PRIMARY KEY,
    VaccineID INT,
    CenterID INT,
    Quantity INT,
    ExpiryDate DATE,
    FOREIGN KEY (VaccineID) REFERENCES Vaccine(VaccineID),
    FOREIGN KEY (CenterID) REFERENCES VaccinationCenter(CenterID)
);
GO

CREATE TABLE VaccinationAppointment (
    AppointmentID INT IDENTITY(1,1) PRIMARY KEY,
    PatientID INT,
    VaccineID INT,
    CenterID INT,
    AppointmentDate DATETIME,
    Status VARCHAR(20) DEFAULT 'Scheduled', -- Scheduled, Completed, Cancelled
    DoseNumber INT,
    StaffID INT,
    FOREIGN KEY (PatientID) REFERENCES Patient(PatientID),
    FOREIGN KEY (VaccineID) REFERENCES Vaccine(VaccineID),
    FOREIGN KEY (CenterID) REFERENCES VaccinationCenter(CenterID),
    FOREIGN KEY (StaffID) REFERENCES Staff(StaffID)
);
GO


CREATE TABLE PatientHealthRecord (
    RecordID INT IDENTITY(1,1) PRIMARY KEY,
    PatientID INT,
    Weight DECIMAL(5,2),
    BloodPressure VARCHAR(20),
    ChronicDiseases NVARCHAR(200),
    Allergies NVARCHAR(200),
    RecordDate DATETIME DEFAULT GETDATE(),
    FOREIGN KEY (PatientID) REFERENCES Patient(PatientID)
);
GO

CREATE TABLE VaccinationHistory (
    HistoryID INT IDENTITY(1,1) PRIMARY KEY,
    AppointmentID INT,
    PatientID INT,
    VaccineID INT,
    CenterID INT,
    StaffID INT,
    VaccinationDate DATETIME,
    DoseNumber INT,
    FOREIGN KEY (AppointmentID) REFERENCES VaccinationAppointment(AppointmentID),
    FOREIGN KEY (PatientID) REFERENCES Patient(PatientID),
    FOREIGN KEY (VaccineID) REFERENCES Vaccine(VaccineID),
    FOREIGN KEY (CenterID) REFERENCES VaccinationCenter(CenterID),
    FOREIGN KEY (StaffID) REFERENCES Staff(StaffID)
);
GO

CREATE TABLE Notification (
    NotificationID INT IDENTITY(1,1) PRIMARY KEY,
    PatientID INT,
    Message NVARCHAR(200),
    DateSent DATETIME DEFAULT GETDATE(),
    Status VARCHAR(20) DEFAULT 'Pending',
    FOREIGN KEY (PatientID) REFERENCES Patient(PatientID)
);
GO

CREATE TABLE PredictiveVaccination (
    PredictID INT IDENTITY(1,1) PRIMARY KEY,
    VaccineID INT,
    CenterID INT,
    ForecastMonth INT,
    ForecastYear INT,
    PredictedQuantity INT,
    CreatedDate DATETIME DEFAULT GETDATE(),
    FOREIGN KEY (VaccineID) REFERENCES Vaccine(VaccineID),
    FOREIGN KEY (CenterID) REFERENCES VaccinationCenter(CenterID)
);
GO

CREATE TABLE AIRecommendations (
    RecommendationID INT IDENTITY(1,1) PRIMARY KEY,
    PatientID INT,
    RecommendationText NVARCHAR(200),
    GeneratedDate DATETIME DEFAULT GETDATE(),
    FOREIGN KEY (PatientID) REFERENCES Patient(PatientID)
);
GO

CREATE TABLE AdverseEffects (
    EffectID INT IDENTITY(1,1) PRIMARY KEY,
    PatientID INT,
    VaccineID INT,
    Description NVARCHAR(200),
    ReportDate DATETIME DEFAULT GETDATE(),
    Severity VARCHAR(50),
    FOREIGN KEY (PatientID) REFERENCES Patient(PatientID),
    FOREIGN KEY (VaccineID) REFERENCES Vaccine(VaccineID)
);
GO

-- ======================================
-- 4. Views
-- ======================================

CREATE VIEW VaccineInventory AS
SELECT v.VaccineID, v.Name AS VaccineName, c.CenterID, c.Name AS CenterName, SUM(s.Quantity) AS TotalQuantity
FROM VaccineStock s
JOIN Vaccine v ON s.VaccineID = v.VaccineID
JOIN VaccinationCenter c ON s.CenterID = c.CenterID
GROUP BY v.VaccineID, v.Name, c.CenterID, c.Name;
GO



CREATE PROCEDURE AddVaccineStock
    @VaccineID INT,
    @CenterID INT,
    @Quantity INT,
    @ExpiryDate DATE
AS
BEGIN
    INSERT INTO VaccineStock(VaccineID, CenterID, Quantity, ExpiryDate)
    VALUES (@VaccineID,@CenterID,@Quantity,@ExpiryDate)
END;
GO

CREATE PROCEDURE ScheduleVaccination
    @PatientID INT,
    @VaccineID INT,
    @CenterID INT,
    @AppointmentDate DATETIME,
    @DoseNumber INT,
    @StaffID INT
AS
BEGIN
    INSERT INTO VaccinationAppointment(PatientID,VaccineID,CenterID,AppointmentDate,DoseNumber,StaffID)
    VALUES (@PatientID,@VaccineID,@CenterID,@AppointmentDate,@DoseNumber,@StaffID)
END;
GO

CREATE PROCEDURE GeneratePredictiveVaccination
AS
BEGIN
    INSERT INTO PredictiveVaccination(VaccineID, CenterID, ForecastMonth, ForecastYear, PredictedQuantity)
    SELECT VaccineID, CenterID, MONTH(GETDATE())+1, YEAR(GETDATE()), COUNT(*) 
    FROM VaccinationAppointment
    WHERE AppointmentDate >= DATEADD(MONTH,-3,GETDATE())
    GROUP BY VaccineID, CenterID
END;
GO



CREATE TRIGGER CheckPatientHealthBeforeVaccination
ON PatientHealthRecord
AFTER INSERT, UPDATE
AS
BEGIN
    DECLARE @PatientID INT, @Weight DECIMAL(5,2);
    SELECT @PatientID=PatientID, @Weight=Weight FROM inserted;

    IF @Weight < 30
    BEGIN
        INSERT INTO Notification(PatientID, Message, Status)
        VALUES (@PatientID,'Patient may not be eligible for vaccination due to low weight','Pending');
    END
END;
GO

CREATE TRIGGER UpdateVaccinationHistoryAfterAppointment
ON VaccinationAppointment
AFTER UPDATE
AS
BEGIN
    INSERT INTO VaccinationHistory(AppointmentID, PatientID, VaccineID, CenterID, StaffID, VaccinationDate, DoseNumber)
    SELECT AppointmentID, PatientID, VaccineID, CenterID, StaffID, AppointmentDate, DoseNumber
    FROM inserted
    WHERE Status='Completed';
END;
GO



INSERT INTO Patient (FullName, Gender, DateOfBirth, Phone, Email, Address)
VALUES
('Ali Ahmed','M','2015-05-20','0100000001','ali@example.com','Cairo'),
('Sara Mohamed','F','2018-12-10','0100000002','sara@example.com','Giza');
GO

INSERT INTO Staff (FullName, Role, Email, Phone, HireDate)
VALUES
('Dr. Mahmoud','Doctor','mahmoud@hospital.com','0100111222','2020-01-15'),
('Nurse Hana','Nurse','hana@hospital.com','0100222333','2021-06-20');
GO

INSERT INTO VaccinationCenter (Name, Location, Phone)
VALUES
('Cairo Health Center','Cairo','022334455'),
('Giza Health Center','Giza','023445566');
GO

INSERT INTO Vaccine (Name, Manufacturer, RequiredDoses, AgeGroup)
VALUES
('MMR','Pfizer',2,'Child'),
('COVID-19','Moderna',2,'Adult');
GO

INSERT INTO VaccineStock (VaccineID, CenterID, Quantity, ExpiryDate)
VALUES
(1,1,100,'2026-12-31'),
(2,1,200,'2026-06-30'),
(1,2,80,'2026-12-31');
GO