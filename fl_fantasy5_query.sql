EXEC misordered_number_check;
EXEC weekday_time_stats;
EXEC single_number_stats;
EXEC double_number_stats;
EXEC triple_number_stats;
EXEC best_lines;
SELECT * FROM fl_fantasy5_all_lines;

CREATE TABLE fl_fantasy5(
	draw_date DATE,
	draw_time_is_eve TINYINT CHECK(
		draw_time_is_eve <= 1 OR draw_time_is_eve = 255
	),
	num1 TINYINT CHECK(num1 >= 1 AND num1 <= 36),
	num2 TINYINT CHECK(num2 >= 1 AND num2 <= 36),
	num3 TINYINT CHECK(num3 >= 1 AND num3 <= 36),
	num4 TINYINT CHECK(num4 >= 1 AND num4 <= 36),
	num5 TINYINT CHECK(num5 >= 1 AND num5 <= 36),
	match_5_winners INT,
	match_4_winners INT,
	match_3_winners INT,
	match_2_winners INT,
	match_5_prize DECIMAL(8, 2),
	match_4_prize DECIMAL(5, 2),
	match_3_prize DECIMAL(4, 2),
	PRIMARY KEY(draw_date, draw_time_is_eve)
);

INSERT INTO fl_fantasy5 VALUES(
	'2023-08-14', 1,
	3, 7, 9, 20, 25,
	5, 198, 6611, 57648,
	24218.62, 98.50, 8.00
);

SELECT * FROM fl_fantasy5
ORDER BY draw_date DESC;

CREATE FUNCTION fn_weekday(
	@draw_date DATE,
	@draw_time_is_eve TINYINT
) RETURNS VARCHAR(9)
AS BEGIN
	DECLARE @weekday VARCHAR(9);
	SELECT @weekday = CASE DATEPART("weekday", @draw_date)
		WHEN 1 THEN 'Sunday'
		WHEN 2 THEN 'Monday'
		WHEN 3 THEN 'Tuesday'
		WHEN 4 THEN 'Wednesday'
		WHEN 5 THEN 'Thursday'
		WHEN 6 THEN 'Friday'
		WHEN 7 THEN 'Saturday'
		ELSE 'error'
		END
	FROM fl_fantasy5
	WHERE draw_date = @draw_date AND draw_time_is_eve = @draw_time_is_eve;
	RETURN @weekday;
END;

CREATE FUNCTION fn_prize_pool(
	@draw_date DATE,
	@draw_time_is_eve TINYINT
) RETURNS INT
AS BEGIN
	DECLARE @prize_pool INT;
	SELECT @prize_pool = CASE match_5_winners
		WHEN 0 THEN match_4_winners * match_4_prize + match_3_winners * (match_3_prize + .25) --estimate
		ELSE match_5_winners * match_5_prize / .62 --exact
		END
	FROM fl_fantasy5
	WHERE draw_date = @draw_date AND draw_time_is_eve = @draw_time_is_eve;
	RETURN @prize_pool;
END;

CREATE FUNCTION fn_adjusted_prize(
	@num_matches TINYINT,
	@draw_date DATE,
	@draw_time_is_eve TINYINT
) RETURNS FLOAT
AS BEGIN
	DECLARE @adjusted_prize FLOAT;
	DECLARE @prize_pool INT = dbo.fn_prize_pool(@draw_date, @draw_time_is_eve);
	SELECT @adjusted_prize = CASE @num_matches
		WHEN 5 THEN @prize_pool * .62 / (match_5_winners + 1)
		WHEN 4 THEN CASE match_5_winners
			WHEN 0 THEN match_4_prize
			ELSE FLOOR(@prize_pool * .1 / (match_4_winners + 1) * 2) / 2
			END
		WHEN 3 THEN CASE match_5_winners
			WHEN 0 THEN match_3_prize
			ELSE FLOOR(@prize_pool * .28 / (match_3_winners + 1) * 2) / 2
			END
		WHEN 2 THEN 0.50721080279303513485453795507481
		ELSE 0.00 --should never get here in practice
		END
	FROM fl_fantasy5
	WHERE draw_date = @draw_date AND draw_time_is_eve = @draw_time_is_eve;
	RETURN @adjusted_prize;
END;

CREATE FUNCTION fn_ev(
	@draw_date DATE,
	@draw_time_is_eve TINYINT
) RETURNS FLOAT
AS BEGIN
	DECLARE @ev FLOAT;
	SELECT @ev = (
		dbo.fn_adjusted_prize(5, @draw_date, @draw_time_is_eve) * 1
	+	dbo.fn_adjusted_prize(4, @draw_date, @draw_time_is_eve) * 155
	+	dbo.fn_adjusted_prize(3, @draw_date, @draw_time_is_eve) * 4650
	+	dbo.fn_adjusted_prize(2, @draw_date, @draw_time_is_eve) * 44950
	) / 376992
	FROM fl_fantasy5
	WHERE draw_date = @draw_date AND draw_time_is_eve = @draw_time_is_eve;
	RETURN @ev;
END;

ALTER TABLE fl_fantasy5
ADD day_of_week AS dbo.fn_weekday(draw_date, draw_time_is_eve);

ALTER TABLE fl_fantasy5
ADD prize_pool AS dbo.fn_prize_pool(draw_date, draw_time_is_eve);

ALTER TABLE fl_fantasy5
ADD ev AS dbo.fn_ev(draw_date, draw_time_is_eve);

CREATE PROCEDURE misordered_number_check AS
SELECT * FROM fl_fantasy5
WHERE num1 >= num2 OR num2 >= num3 OR num3 >= num4 OR num4 >= num5;

CREATE PROCEDURE weekday_stats AS BEGIN
	SELECT day_of_week,
	AVG(prize_pool) AS avg_prize_pool,
	AVG(ev) AS avg_ev,
	COUNT(draw_date) AS freq
	FROM fl_fantasy5
	GROUP BY day_of_week ORDER BY avg_ev DESC;
END;

CREATE PROCEDURE weekday_time_stats AS BEGIN
	SELECT
	NULL AS day_of_week,
	NULL AS draw_time_is_eve,
	AVG(prize_pool) AS avg_prize_pool,
	AVG(ev) AS avg_ev,
	COUNT(draw_date) AS freq
	FROM fl_fantasy5
	UNION SELECT
	day_of_week,
	NULL AS draw_time_is_eve,
	AVG(prize_pool) AS avg_prize_pool,
	AVG(ev) AS avg_ev,
	COUNT(draw_date) AS freq
	FROM fl_fantasy5
	GROUP BY day_of_week
	UNION SELECT
	NULL AS day_of_week,
	draw_time_is_eve,
	AVG(prize_pool) AS avg_prize_pool,
	AVG(ev) AS avg_ev,
	COUNT(draw_date) AS freq
	FROM fl_fantasy5
	GROUP BY draw_time_is_eve
	UNION SELECT
	day_of_week,
	draw_time_is_eve,
	AVG(prize_pool) AS avg_prize_pool,
	AVG(ev) AS avg_ev,
	COUNT(draw_date) AS freq
	FROM fl_fantasy5
	GROUP BY day_of_week, draw_time_is_eve
	ORDER BY avg_ev DESC;
END;

CREATE PROCEDURE single_number_stats AS BEGIN
	DECLARE @ind_report TABLE(ball_num TINYINT, avg_ev FLOAT, freq INT, avg_ev_5th_pctl FLOAT);
	DECLARE @bnum TINYINT, @avg_ev FLOAT, @freq INT, @ae5p FLOAT, @stdev_ev_all_draws FLOAT;
	SELECT @stdev_ev_all_draws = STDEV(ev) FROM fl_fantasy5;
	SET @bnum = 1;
	WHILE @bnum <= 36 BEGIN
		SELECT ev INTO #fl_fantasy5_filtered FROM fl_fantasy5
		WHERE num1 = @bnum OR num2 = @bnum OR num3 = @bnum OR num4 = @bnum OR num5 = @bnum;
		SELECT @avg_ev = AVG(ev) FROM #fl_fantasy5_filtered;
		SELECT @freq = COUNT(ev) FROM #fl_fantasy5_filtered;
		SET @ae5p = CASE @freq
			WHEN 0 THEN 0.0
			ELSE @avg_ev - 1.645 * @stdev_ev_all_draws / SQRT(@freq)
			END;
		INSERT INTO @ind_report VALUES(@bnum, @avg_ev, @freq, @ae5p);
		DROP TABLE #fl_fantasy5_filtered;
		SET @bnum += 1;
	END;
	SELECT * FROM @ind_report
	ORDER BY avg_ev_5th_pctl DESC;
END;

--assumes n1<n2<n3<n4<n5 to improve performance
CREATE PROCEDURE double_number_stats AS BEGIN
	DECLARE @pair_report TABLE(ball_num1 TINYINT, ball_num2 TINYINT, avg_ev FLOAT, freq INT,
	avg_ev_5th_pctl FLOAT);
	DECLARE @bnum1 TINYINT, @bnum2 TINYINT, @avg_ev FLOAT, @freq INT, @ae5p FLOAT,
	@stdev_ev_all_draws FLOAT;
	SELECT @stdev_ev_all_draws = STDEV(ev) FROM fl_fantasy5;
	SET @bnum1 = 1;
	WHILE @bnum1 <= 35 BEGIN
		SET @bnum2 = @bnum1 + 1;
		WHILE @bnum2 <= 36 BEGIN
			SELECT ev INTO #fl_fantasy5_filtered FROM fl_fantasy5
			WHERE (num1 = @bnum1 OR num2 = @bnum1 OR num3 = @bnum1 OR num4 = @bnum1)
			AND (num2 = @bnum2 OR num3 = @bnum2 OR num4 = @bnum2 OR num5 = @bnum2);
			SELECT @avg_ev = AVG(ev) FROM #fl_fantasy5_filtered;
			SELECT @freq = COUNT(ev) FROM #fl_fantasy5_filtered;
			SET @ae5p = CASE @freq
				WHEN 0 THEN 0.0
				ELSE @avg_ev - 1.645 * @stdev_ev_all_draws / SQRT(@freq)
				END;
			INSERT INTO @pair_report VALUES(@bnum1, @bnum2, @avg_ev, @freq, @ae5p);
			DROP TABLE #fl_fantasy5_filtered;
			SET @bnum2 += 1;
		END;
		SET @bnum1 += 1;
	END;
	SELECT * FROM @pair_report
	ORDER BY avg_ev_5th_pctl DESC;
END;

--assumes n1<n2<n3<n4<n5 to improve performance
CREATE PROCEDURE triple_number_stats AS BEGIN
	DECLARE @triad_report TABLE(ball_num1 TINYINT, ball_num2 TINYINT, ball_num3 TINYINT, avg_ev FLOAT, freq INT,
	avg_ev_5th_pctl FLOAT);
	DECLARE @bnum1 TINYINT, @bnum2 TINYINT, @bnum3 TINYINT, @avg_ev FLOAT, @freq INT, @ae5p FLOAT,
	@stdev_ev_all_draws FLOAT, @avg_ev_all_draws FLOAT;
	SELECT @stdev_ev_all_draws = STDEV(ev) FROM fl_fantasy5;
	SELECT @avg_ev_all_draws = AVG(ev) FROM fl_fantasy5;
	SET @bnum1 = 1;
	WHILE @bnum1 <= 34 BEGIN
		SET @bnum2 = @bnum1 + 1;
		WHILE @bnum2 <= 35 BEGIN
			SET @bnum3 = @bnum2 + 1;
			WHILE @bnum3 <= 36 BEGIN
				SELECT ev INTO #fl_fantasy5_filtered FROM fl_fantasy5
				WHERE (num1 = @bnum1 OR num2 = @bnum1 OR num3 = @bnum1)
				AND (num2 = @bnum2 OR num3 = @bnum2 OR num4 = @bnum2)
				AND (num3 = @bnum3 OR num4 = @bnum3 OR num5 = @bnum3);
				SELECT @avg_ev = AVG(ev) FROM #fl_fantasy5_filtered;
				IF @avg_ev IS NULL BEGIN
					SET @avg_ev = @avg_ev_all_draws;
				END;
				SELECT @freq = COUNT(ev) FROM #fl_fantasy5_filtered;
				SET @ae5p = CASE @freq
					WHEN 0 THEN 0.0
					ELSE @avg_ev - 1.645 * @stdev_ev_all_draws / SQRT(@freq)
					END;
				INSERT INTO @triad_report VALUES(@bnum1, @bnum2, @bnum3, @avg_ev, @freq, @ae5p);
				DROP TABLE #fl_fantasy5_filtered;
				SET @bnum3 += 1;
			END;
			SET @bnum2 += 1;
		END;
		SET @bnum1 += 1;
	END;
	SELECT * FROM @triad_report
	ORDER BY avg_ev_5th_pctl DESC;
END;

--assumes n1<n2<n3<n4<n5 to improve performance
CREATE PROCEDURE best_lines AS BEGIN
	DROP TABLE fl_fantasy5_all_lines;
	CREATE TABLE fl_fantasy5_all_lines(num1 TINYINT, num2 TINYINT, num3 TINYINT, num4 TINYINT, num5 TINYINT,
	expected_ev FLOAT, expected_ev_5th_pctl FLOAT);
	--Calculate weights for each size of number group
	/*new weight algorithm*/
	DECLARE @normalizer FLOAT = 3.0 / 55;
	DECLARE @single_weight FLOAT = @normalizer * 5;
	DECLARE @double_weight FLOAT = @normalizer * 10;
	DECLARE @triple_weight FLOAT = @normalizer * 10.0 / 3;
	/*old weight algorithm
	DECLARE @normalizer FLOAT = 1.0 / (SQRT(5.0 / 36) + SQRT(10.0 / 630) + SQRT(10.0 / 7140));
	DECLARE @single_weight FLOAT = @normalizer * SQRT(5.0 / 36);
	DECLARE @double_weight FLOAT = @normalizer * SQRT(10.0 / 630);
	DECLARE @triple_weight FLOAT = @normalizer * SQRT(10.0 / 7140);*/
	--Compute EV tables
	DECLARE @single_stats TABLE(ball_num TINYINT,
	avg_ev FLOAT, freq INT, avg_ev_5th_pctl FLOAT);
	INSERT @single_stats EXEC single_number_stats;
	DECLARE @double_stats TABLE(ball_num1 TINYINT, ball_num2 TINYINT,
	avg_ev FLOAT, freq INT, avg_ev_5th_pctl FLOAT);
	INSERT @double_stats EXEC double_number_stats;
	DECLARE @triple_stats TABLE(ball_num1 TINYINT, ball_num2 TINYINT, ball_num3 TINYINT,
	avg_ev FLOAT, freq INT, avg_ev_5th_pctl FLOAT);
	INSERT @triple_stats EXEC triple_number_stats;
	--Set up loop
	DECLARE @bnum1 TINYINT, @bnum2 TINYINT, @bnum3 TINYINT, @bnum4 TINYINT, @bnum5 TINYINT,
	@e1 FLOAT, @e2 FLOAT, @e3 FLOAT, @e4 FLOAT, @e5 FLOAT,
	@e12 FLOAT, @e13 FLOAT, @e14 FLOAT, @e15 FLOAT, @e23 FLOAT,
	@e24 FLOAT, @e25 FLOAT, @e34 FLOAT, @e35 FLOAT, @e45 FLOAT,
	@e123 FLOAT, @e124 FLOAT, @e125 FLOAT, @e134 FLOAT, @e135 FLOAT,
	@e145 FLOAT, @e234 FLOAT, @e235 FLOAT, @e245 FLOAT, @e345 FLOAT,
	@single_ae FLOAT, @double_ae FLOAT, @triple_ae FLOAT, @ee FLOAT,
	@e5p1 FLOAT, @e5p2 FLOAT, @e5p3 FLOAT, @e5p4 FLOAT, @e5p5 FLOAT,
	@e5p12 FLOAT, @e5p13 FLOAT, @e5p14 FLOAT, @e5p15 FLOAT, @e5p23 FLOAT,
	@e5p24 FLOAT, @e5p25 FLOAT, @e5p34 FLOAT, @e5p35 FLOAT, @e5p45 FLOAT,
	@e5p123 FLOAT, @e5p124 FLOAT, @e5p125 FLOAT, @e5p134 FLOAT, @e5p135 FLOAT,
	@e5p145 FLOAT, @e5p234 FLOAT, @e5p235 FLOAT, @e5p245 FLOAT, @e5p345 FLOAT,
	@single_ae5p FLOAT, @double_ae5p FLOAT, @triple_ae5p FLOAT, @ee5p FLOAT;
	SET @bnum1 = 1;
	WHILE @bnum1 <= 32 BEGIN
		SET @bnum2 = @bnum1 + 1;
		WHILE @bnum2 <= 33 BEGIN
			SET @bnum3 = @bnum2 + 1;
			WHILE @bnum3 <= 34 BEGIN
				SET @bnum4 = @bnum3 + 1;
				WHILE @bnum4 <= 35 BEGIN
					SET @bnum5 = @bnum4 + 1;
					WHILE @bnum5 <= 36 BEGIN
						--Look up EV for each number set
						SELECT @e1 = avg_ev FROM @single_stats
						WHERE ball_num = @bnum1;
						SELECT @e2 = avg_ev FROM @single_stats
						WHERE ball_num = @bnum2;
						SELECT @e3 = avg_ev FROM @single_stats
						WHERE ball_num = @bnum3;
						SELECT @e4 = avg_ev FROM @single_stats
						WHERE ball_num = @bnum4;
						SELECT @e5 = avg_ev FROM @single_stats
						WHERE ball_num = @bnum5;
						SELECT @e12 = avg_ev FROM @double_stats
						WHERE ball_num1 = @bnum1 AND ball_num2 = @bnum2;
						SELECT @e13 = avg_ev FROM @double_stats
						WHERE ball_num1 = @bnum1 AND ball_num2 = @bnum3;
						SELECT @e14 = avg_ev FROM @double_stats
						WHERE ball_num1 = @bnum1 AND ball_num2 = @bnum4;
						SELECT @e15 = avg_ev FROM @double_stats
						WHERE ball_num1 = @bnum1 AND ball_num2 = @bnum5;
						SELECT @e23 = avg_ev FROM @double_stats
						WHERE ball_num1 = @bnum2 AND ball_num2 = @bnum3;
						SELECT @e24 = avg_ev FROM @double_stats
						WHERE ball_num1 = @bnum2 AND ball_num2 = @bnum4;
						SELECT @e25 = avg_ev FROM @double_stats
						WHERE ball_num1 = @bnum2 AND ball_num2 = @bnum5;
						SELECT @e34 = avg_ev FROM @double_stats
						WHERE ball_num1 = @bnum3 AND ball_num2 = @bnum4;
						SELECT @e35 = avg_ev FROM @double_stats
						WHERE ball_num1 = @bnum3 AND ball_num2 = @bnum5;
						SELECT @e45 = avg_ev FROM @double_stats
						WHERE ball_num1 = @bnum4 AND ball_num2 = @bnum5;
						SELECT @e123 = avg_ev FROM @triple_stats
						WHERE ball_num1 = @bnum1 AND ball_num2 = @bnum2 AND ball_num3 = @bnum3;
						SELECT @e124 = avg_ev FROM @triple_stats
						WHERE ball_num1 = @bnum1 AND ball_num2 = @bnum2 AND ball_num3 = @bnum4;
						SELECT @e125 = avg_ev FROM @triple_stats
						WHERE ball_num1 = @bnum1 AND ball_num2 = @bnum2 AND ball_num3 = @bnum5;
						SELECT @e134 = avg_ev FROM @triple_stats
						WHERE ball_num1 = @bnum1 AND ball_num2 = @bnum3 AND ball_num3 = @bnum4;
						SELECT @e135 = avg_ev FROM @triple_stats
						WHERE ball_num1 = @bnum1 AND ball_num2 = @bnum3 AND ball_num3 = @bnum5;
						SELECT @e145 = avg_ev FROM @triple_stats
						WHERE ball_num1 = @bnum1 AND ball_num2 = @bnum4 AND ball_num3 = @bnum5;
						SELECT @e234 = avg_ev FROM @triple_stats
						WHERE ball_num1 = @bnum2 AND ball_num2 = @bnum3 AND ball_num3 = @bnum4;
						SELECT @e235 = avg_ev FROM @triple_stats
						WHERE ball_num1 = @bnum2 AND ball_num2 = @bnum3 AND ball_num3 = @bnum5;
						SELECT @e245 = avg_ev FROM @triple_stats
						WHERE ball_num1 = @bnum2 AND ball_num2 = @bnum4 AND ball_num3 = @bnum5;
						SELECT @e345 = avg_ev FROM @triple_stats
						WHERE ball_num1 = @bnum3 AND ball_num2 = @bnum4 AND ball_num3 = @bnum5;
						--Average the EVs for each size of number set
						SET @single_ae = (
							@e1 + @e2 + @e3 + @e4 + @e5
						) / 5;
						SET @double_ae = (
							@e12 + @e13 + @e14 + @e15 + @e23 + @e24 + @e25 + @e34 + @e35 + @e45
						) / 10;
						SET @triple_ae = (
							@e123 + @e124 + @e125 + @e134 + @e135 + @e145 + @e234 + @e235 + @e245 + @e345
						) / 10;
						--Weight the average EVs
						SET @ee = @single_ae * @single_weight
							+ @double_ae * @double_weight
							+ @triple_ae * @triple_weight;
						--Repeat previous steps for 5th-percentile EV
						SELECT @e5p1 = avg_ev_5th_pctl FROM @single_stats
						WHERE ball_num = @bnum1;
						SELECT @e5p2 = avg_ev_5th_pctl FROM @single_stats
						WHERE ball_num = @bnum2;
						SELECT @e5p3 = avg_ev_5th_pctl FROM @single_stats
						WHERE ball_num = @bnum3;
						SELECT @e5p4 = avg_ev_5th_pctl FROM @single_stats
						WHERE ball_num = @bnum4;
						SELECT @e5p5 = avg_ev_5th_pctl FROM @single_stats
						WHERE ball_num = @bnum5;
						SELECT @e5p12 = avg_ev_5th_pctl FROM @double_stats
						WHERE ball_num1 = @bnum1 AND ball_num2 = @bnum2;
						SELECT @e5p13 = avg_ev_5th_pctl FROM @double_stats
						WHERE ball_num1 = @bnum1 AND ball_num2 = @bnum3;
						SELECT @e5p14 = avg_ev_5th_pctl FROM @double_stats
						WHERE ball_num1 = @bnum1 AND ball_num2 = @bnum4;
						SELECT @e5p15 = avg_ev_5th_pctl FROM @double_stats
						WHERE ball_num1 = @bnum1 AND ball_num2 = @bnum5;
						SELECT @e5p23 = avg_ev_5th_pctl FROM @double_stats
						WHERE ball_num1 = @bnum2 AND ball_num2 = @bnum3;
						SELECT @e5p24 = avg_ev_5th_pctl FROM @double_stats
						WHERE ball_num1 = @bnum2 AND ball_num2 = @bnum4;
						SELECT @e5p25 = avg_ev_5th_pctl FROM @double_stats
						WHERE ball_num1 = @bnum2 AND ball_num2 = @bnum5;
						SELECT @e5p34 = avg_ev_5th_pctl FROM @double_stats
						WHERE ball_num1 = @bnum3 AND ball_num2 = @bnum4;
						SELECT @e5p35 = avg_ev_5th_pctl FROM @double_stats
						WHERE ball_num1 = @bnum3 AND ball_num2 = @bnum5;
						SELECT @e5p45 = avg_ev_5th_pctl FROM @double_stats
						WHERE ball_num1 = @bnum4 AND ball_num2 = @bnum5;
						SELECT @e5p123 = avg_ev_5th_pctl FROM @triple_stats
						WHERE ball_num1 = @bnum1 AND ball_num2 = @bnum2 AND ball_num3 = @bnum3;
						SELECT @e5p124 = avg_ev_5th_pctl FROM @triple_stats
						WHERE ball_num1 = @bnum1 AND ball_num2 = @bnum2 AND ball_num3 = @bnum4;
						SELECT @e5p125 = avg_ev_5th_pctl FROM @triple_stats
						WHERE ball_num1 = @bnum1 AND ball_num2 = @bnum2 AND ball_num3 = @bnum5;
						SELECT @e5p134 = avg_ev_5th_pctl FROM @triple_stats
						WHERE ball_num1 = @bnum1 AND ball_num2 = @bnum3 AND ball_num3 = @bnum4;
						SELECT @e5p135 = avg_ev_5th_pctl FROM @triple_stats
						WHERE ball_num1 = @bnum1 AND ball_num2 = @bnum3 AND ball_num3 = @bnum5;
						SELECT @e5p145 = avg_ev_5th_pctl FROM @triple_stats
						WHERE ball_num1 = @bnum1 AND ball_num2 = @bnum4 AND ball_num3 = @bnum5;
						SELECT @e5p234 = avg_ev_5th_pctl FROM @triple_stats
						WHERE ball_num1 = @bnum2 AND ball_num2 = @bnum3 AND ball_num3 = @bnum4;
						SELECT @e5p235 = avg_ev_5th_pctl FROM @triple_stats
						WHERE ball_num1 = @bnum2 AND ball_num2 = @bnum3 AND ball_num3 = @bnum5;
						SELECT @e5p245 = avg_ev_5th_pctl FROM @triple_stats
						WHERE ball_num1 = @bnum2 AND ball_num2 = @bnum4 AND ball_num3 = @bnum5;
						SELECT @e5p345 = avg_ev_5th_pctl FROM @triple_stats
						WHERE ball_num1 = @bnum3 AND ball_num2 = @bnum4 AND ball_num3 = @bnum5;
						SET @single_ae5p = (
							@e5p1 + @e5p2 + @e5p3 + @e5p4 + @e5p5
						) / 5;
						SET @double_ae5p = (
							@e5p12 + @e5p13 + @e5p14 + @e5p15 + @e5p23
							+ @e5p24 + @e5p25 + @e5p34 + @e5p35 + @e5p45
						) / 10;
						SET @triple_ae5p = (
							@e5p123 + @e5p124 + @e5p125 + @e5p134 + @e5p135
							+ @e5p145 + @e5p234 + @e5p235 + @e5p245 + @e5p345
						) / 10;
						SET @ee5p = @single_ae5p * @single_weight
							+ @double_ae5p * @double_weight
							+ @triple_ae5p * @triple_weight;
						--Populate result table with line
						INSERT INTO fl_fantasy5_all_lines VALUES(
							@bnum1, @bnum2, @bnum3, @bnum4, @bnum5, @ee, @ee5p
						);
						--Notify user of progress
						PRINT CONCAT('Tested ', @bnum1, '-', @bnum2, '-', @bnum3, '-', @bnum4, '-', @bnum5);
						SET @bnum5 += 1;
					END;
					SET @bnum4 += 1;
				END;
				SET @bnum3 += 1;
			END;
			SET @bnum2 += 1;
		END;
		SET @bnum1 += 1;
	END;
	SELECT * FROM fl_fantasy5_all_lines
	ORDER BY expected_ev_5th_pctl DESC;
END;

/*--To Do When Finished:
3 types of "average" draw:
(a) limit as n approaches inf
(b) avg of ev column (whose p2 is based on (a))
(c) plug avg of each other column into ev formula (no basis in (a))
How #plays affects EV
Player count over time (line graph over the years)
How free tix affect EV,#plays next draw
--Assumptions:
EZMatch does not affect prize pool
Cents before rounding down has uniform distribution
Adding 1 match-3 winner in a rolldown does not change match-3 prize (or changes by -.0013 cents)*/

SELECT * FROM fl_fantasy5
ORDER BY ev DESC;

DECLARE @focus_num TINYINT = 24;
DECLARE @stats TABLE(ball_num1 TINYINT, ball_num2 TINYINT, ball_num3 TINYINT, avg_ev FLOAT, freq INT,
avg_ev_5th_pctl FLOAT);
INSERT @stats EXEC triple_number_stats;
SELECT * FROM @stats
WHERE ball_num1 = @focus_num OR ball_num2 = @focus_num OR ball_num3 = @focus_num;