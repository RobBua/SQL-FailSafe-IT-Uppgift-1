/* =====================================================================
   FailSafe IT - relationsdatabas (Microsoft SQL Server / LocalDB)
   ===================================================================== */

USE master;
GO
IF DB_ID(N'FailSafeIT') IS NOT NULL
BEGIN
    ALTER DATABASE FailSafeIT SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE FailSafeIT;
END
GO
CREATE DATABASE FailSafeIT;
GO
USE FailSafeIT;
GO

/* =====================================================================
   1. DDL - tabeller (från Lucidchart)
   ===================================================================== */

CREATE TABLE [Kund] (
  [KundID] INT NOT NULL,
  [Organisationsnummer] NVARCHAR(20) NOT NULL,
  [Företagsnamn] NVARCHAR(150) NOT NULL,
  [Epost] NVARCHAR(255),
  [Telefon] NVARCHAR(30),
  PRIMARY KEY ([KundID])
);

-- Alternativnyckel: organisationsnummer ska vara unikt
CREATE UNIQUE INDEX [AK_Kund_Organisationsnummer] ON [Kund] ([Organisationsnummer]);

CREATE TABLE [Specialitet] (
  [SpecialitetID] INT NOT NULL,
  [Namn] NVARCHAR(100) NOT NULL,
  PRIMARY KEY ([SpecialitetID])
);

CREATE UNIQUE INDEX [AK_Specialitet_Namn] ON [Specialitet] ([Namn]);

CREATE TABLE [Konsult] (
  [KonsultID] INT NOT NULL,
  [Personnummer] NVARCHAR(20) NOT NULL,
  [Namn] NVARCHAR(150) NOT NULL,
  [Timpris] DECIMAL(10,2) NOT NULL,
  [SpecialitetID] INT NOT NULL,
  PRIMARY KEY ([KonsultID]),
  CONSTRAINT [FK_Konsult_SpecialitetID]
    FOREIGN KEY ([SpecialitetID])
      REFERENCES [Specialitet]([SpecialitetID])
);

CREATE UNIQUE INDEX [AK_Konsult_Personnummer] ON [Konsult] ([Personnummer]);

-- Kopplingstabell som löser upp M:N mellan Kund och Konsult
CREATE TABLE [Uppdrag] (
  [UppdragID] INT NOT NULL,
  [KundID] INT NOT NULL,
  [KonsultID] INT NOT NULL,
  [Startdatum] DATE NOT NULL,
  [Slutdatum] DATE,
  [Rollbeskrivning] NVARCHAR(500),
  PRIMARY KEY ([UppdragID]),
  CONSTRAINT [FK_Uppdrag_KundID]
    FOREIGN KEY ([KundID])
      REFERENCES [Kund]([KundID]),
  CONSTRAINT [FK_Uppdrag_KonsultID]
    FOREIGN KEY ([KonsultID])
      REFERENCES [Konsult]([KonsultID])
);
GO

/* =====================================================================
   2. DML - testdata
   ===================================================================== */

INSERT INTO Kund (KundID, Organisationsnummer, Företagsnamn, Epost, Telefon) VALUES
(1, N'556123-4567', N'Nordic Bank AB',    N'it@nordicbank.example',         N'08-123 45 67'),
(2, N'556234-5678', N'Svea Logistik AB',  N'kontakt@sveralogistik.example', N'031-234 56 78'),
(3, N'556345-6789', N'Polar Energi AB',   N'info@polarenergi.example',      N'090-345 67 89'),
(4, N'556456-7890', N'Lilla Bageriet AB', N'hej@lillabageriet.example',     N'019-456 78 90');  -- saknar uppdrag

INSERT INTO Specialitet (SpecialitetID, Namn) VALUES
(1, N'Cybersecurity'),
(2, N'DevOps'),
(3, N'C# Developer');

INSERT INTO Konsult (KonsultID, Personnummer, Namn, Timpris, SpecialitetID) VALUES
(1, N'19900412-1234', N'Anna Lindqvist', 1450.00, 1),
(2, N'19850903-2345', N'Erik Johansson', 1250.00, 2),
(3, N'19950120-3456', N'Maria Svensson',  950.00, 3),
(4, N'19880615-4567', N'Omar Hassan',    1100.00, 2);

INSERT INTO Uppdrag (UppdragID, KundID, KonsultID, Startdatum, Slutdatum, Rollbeskrivning) VALUES
(1, 1, 1, '2026-01-12', '2026-06-30', N'Säkerhetsgranskning av API-miljö'),
(2, 1, 2, '2026-09-01', NULL,         N'Uppsättning av CI/CD-pipeline'),
(3, 2, 3, '2026-03-02', '2027-03-01', N'Utveckling av lagerhanteringssystem i C#'),
(4, 3, 1, '2026-10-15', '2027-02-28', N'Penetrationstest av driftmiljö'),
(5, 3, 4, '2025-05-01', '2025-12-19', N'Containerisering och driftsättning i Kubernetes'),
(6, 2, 2, '2026-11-01', '2027-04-30', N'Automatisering av infrastruktur med Terraform');
GO

/* =====================================================================
   3. Frågor
   ===================================================================== */

-- Fråga A: Konsulter med timpris över 1200 kr, dyrast först
SELECT Namn, Timpris
FROM Konsult
WHERE Timpris > 1200
ORDER BY Timpris DESC;
GO

-- Fråga B: Sammanställning över alla uppdrag
SELECT k.Företagsnamn,
       c.Namn AS Konsultnamn,
       u.Startdatum,
       u.Slutdatum
FROM Uppdrag AS u
INNER JOIN Kund    AS k ON k.KundID    = u.KundID
INNER JOIN Konsult AS c ON c.KonsultID = u.KonsultID
ORDER BY k.Företagsnamn, u.Startdatum;
GO

-- Fråga C: Antal aktiva uppdrag per kund (kunder utan aktiva uppdrag visas med 0)
-- Aktivt = har startat och saknar slutdatum eller slutdatum är idag eller senare
SELECT k.Företagsnamn,
       COUNT(u.UppdragID) AS AntalAktivaUppdrag
FROM Kund AS k
LEFT JOIN Uppdrag AS u
       ON u.KundID = k.KundID
      AND u.Startdatum <= CAST(GETDATE() AS DATE)
      AND (u.Slutdatum IS NULL OR u.Slutdatum >= CAST(GETDATE() AS DATE))
GROUP BY k.KundID, k.Företagsnamn
ORDER BY AntalAktivaUppdrag DESC, k.Företagsnamn;
GO

-- Fråga D: Uppdatera timpris för en specifik konsult (Erik Johansson: 1250 -> 1350)
UPDATE Konsult
SET Timpris = 1350.00
WHERE Personnummer = N'19850903-2345';

SELECT Namn, Timpris FROM Konsult WHERE Personnummer = N'19850903-2345';
GO

-- Fråga E: Ta bort en kund, men bara om kunden saknar aktiva uppdrag.
DELETE FROM Kund
WHERE KundID = 4
  AND NOT EXISTS (
        SELECT 1
        FROM Uppdrag AS u
        WHERE u.KundID = Kund.KundID
          AND u.Startdatum <= CAST(GETDATE() AS DATE)
          AND (u.Slutdatum IS NULL OR u.Slutdatum >= CAST(GETDATE() AS DATE))
  );


SELECT KundID, Företagsnamn FROM Kund;
GO