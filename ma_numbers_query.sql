CREATE TABLE ma_numbers(
	draw_date DATE,
	draw_time_is_eve BIT,
	num1 TINYINT CHECK(num1 >= 0 AND num1 <= 9),
	num2 TINYINT CHECK(num2 >= 0 AND num2 <= 9),
	num3 TINYINT CHECK(num3 >= 0 AND num3 <= 9),
	num4 TINYINT CHECK(num4 >= 0 AND num4 <= 9),
	ex_4_prize INT NOT NULL,
	ex_3_prize INT NOT NULL,
	ex_2_prize INT NOT NULL,
	ex_1_prize INT NOT NULL,
	any_4_prize INT NOT NULL,
	any_first_3_prize INT NOT NULL,
	any_last_3_prize INT NOT NULL,
	ex_4_winners INT NOT NULL,
	ex_3_winners INT NOT NULL,
	ex_2_winners INT NOT NULL,
	ex_1_winners INT NOT NULL,
	any_4_winners INT NOT NULL,
	any_first_3_winners INT NOT NULL,
	any_last_3_winners INT NOT NULL,
	PRIMARY KEY(draw_date, draw_time_is_eve)
);

INSERT INTO ma_numbers VALUES(
	'2023-10-13', 1,
	0, 5, 7, 0,
	7563, 1059, 91, 9,
	630, 176, 176,
	3, 160, 67, 329,
	31, 408, 312
);

-- Helps see most recent data entry
SELECT * FROM ma_numbers
ORDER BY draw_date DESC, draw_time_is_eve DESC;

UPDATE ma_numbers
SET draw_time_is_eve = 0
WHERE draw_date = '2022-06-01';

-- Helps see if forgot to change number
SELECT * FROM ma_numbers
ORDER BY num1, num2, num3, num4;

-- Helps see if misplaced 4-digit number
SELECT * FROM ma_numbers
WHERE num1 * 1000 + num2 * 100 + num3 * 10 + num4 = ex_4_prize;

SELECT * FROM ma_numbers
ORDER BY ex_4_prize DESC;

SELECT num3, num4, AVG(ex_4_prize) AS ae4p, COUNT(ex_4_prize) AS ct FROM ma_numbers
GROUP BY num3, num4 ORDER BY ae4p DESC;

-- To toggle between first three and last three:
-- replace all 30 instances of "num1" with "num4"
SELECT CASE
	WHEN num1 <= num2 AND num1 <= num3 THEN num1
	WHEN num2 <= num1 AND num2 <= num3 THEN num2
	ELSE num3
END AS min_num, CASE
	WHEN (num1 <= num2 AND num1 >= num3) OR (num1 >= num2 AND num1 <= num3) THEN num1
	WHEN (num2 <= num1 AND num2 >= num3) OR (num2 >= num1 AND num2 <= num3) THEN num2
	ELSE num3
END AS mid_num, CASE
	WHEN num1 >= num2 AND num1 >= num3 THEN num1
	WHEN num2 >= num1 AND num2 >= num3 THEN num2
	ELSE num3
END AS max_num, AVG(ex_4_prize) AS ae4p, COUNT(ex_4_prize) AS ct FROM ma_numbers
GROUP BY CASE
	WHEN num1 <= num2 AND num1 <= num3 THEN num1
	WHEN num2 <= num1 AND num2 <= num3 THEN num2
	ELSE num3
END, CASE
	WHEN (num1 <= num2 AND num1 >= num3) OR (num1 >= num2 AND num1 <= num3) THEN num1
	WHEN (num2 <= num1 AND num2 >= num3) OR (num2 >= num1 AND num2 <= num3) THEN num2
	ELSE num3
END, CASE
	WHEN num1 >= num2 AND num1 >= num3 THEN num1
	WHEN num2 >= num1 AND num2 >= num3 THEN num2
	ELSE num3
END ORDER BY ae4p DESC;

SELECT draw_time_is_eve,
	AVG(ex_4_winners) AS ae4w,
	AVG(ex_3_winners) AS ae3w,
	AVG(ex_2_winners) AS ae2w,
	AVG(ex_1_winners) AS ae1w,
	AVG(any_4_winners) AS aa4w,
	AVG(any_first_3_winners) AS aaf3w,
	AVG(any_last_3_winners) AS aal3w FROM ma_numbers
GROUP BY draw_time_is_eve;