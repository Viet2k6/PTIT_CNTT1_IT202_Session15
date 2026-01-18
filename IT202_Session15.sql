create database Session15;
use Session15;

create table users(
	user_id int primary key auto_increment,
    username varchar(50) unique not null,
    password varchar(255) not null,
    email varchar(100) unique not null,
    created_at datetime default current_timestamp
);

create table posts(
	post_id int primary key auto_increment,
    user_id int,
    content text,
    like_count int default 0,
    created_at datetime default current_timestamp,
    foreign key(user_id) references users(user_id) on delete cascade
);

create table comments(
	comment_id int primary key auto_increment,
    post_id int,
    user_id int,
    content text,
    created_at datetime default current_timestamp,
    foreign key(post_id) references posts(post_id) on delete cascade,
    foreign key(user_id) references users(user_id) on delete cascade
);

create table likes(
	user_id int,
    post_id int,
    created_at datetime default current_timestamp,
    primary key(user_id, post_id),
    foreign key(user_id) references users(user_id) on delete cascade,
    foreign key(post_id) references posts(post_id) on delete cascade
);

create table friends(
	user_id int,
    friend_id int,
    status enum('pending','accepted') default 'pending',
    created_at datetime default current_timestamp,
    primary key(user_id, friend_id),
    foreign key(user_id) references users(user_id) on delete cascade,
    foreign key(friend_id) references users(user_id) on delete cascade
);

create table user_logs(
	log_id int primary key auto_increment,
    user_id int,
    action varchar(100),
    log_time datetime default current_timestamp
);

create table post_logs(
	log_id int primary key auto_increment,
    post_id int,
    user_id int,
    action varchar(100),
    log_time datetime default current_timestamp
);

create table friend_logs(
	log_id int primary key auto_increment,
    sender_id int,
    receiver_id int,
    action varchar(100),
    log_time datetime default current_timestamp
);

-- bài 1: đăng ký thành viên
delimiter $$

create procedure sp_register_user(
	p_username varchar(50),
    p_password varchar(255),
    p_email varchar(100)
)
begin
	declare count_check int;

	select count(*) into count_check
	from users
	where username = p_username;

	if count_check > 0 then
		signal sqlstate '45000'
        set message_text = 'username đã tồn tại';
	end if;

	select count(*) into count_check
	from users
	where email = p_email;

	if count_check > 0 then
		signal sqlstate '45000'
        set message_text = 'email đã tồn tại';
	end if;

	insert into users(username, password, email)
	values(p_username, p_password, p_email);
end $$

delimiter ;

delimiter $$

create trigger trigger_after_insert_user
after insert on users
for each row
begin
	insert into user_logs(user_id, action)
	values(new.user_id, 'đăng ký tài khoản');
end $$

delimiter ;

-- bài 2: đăng bài viết
delimiter $$

create procedure sp_create_post(
	p_user_id int,
    p_content text
)
begin
	if p_content is null or trim(p_content) = '' then
		signal sqlstate '45000'
        set message_text = 'nội dung bài viết không được rỗng';
	end if;

	insert into posts(user_id, content)
	values(p_user_id, p_content);
end $$

delimiter ;

delimiter $$

create trigger trigger_after_insert_post
after insert on posts
for each row
begin
	insert into post_logs(post_id, user_id, action)
	values(new.post_id, new.user_id, 'đăng bài viết');
end $$

delimiter ;

-- bài 3: thích / bỏ thích bài viết
delimiter $$

create trigger trigger_after_insert_like
after insert on likes
for each row
begin
	update posts
	set like_count = like_count + 1
	where post_id = new.post_id;
end $$

delimiter ;

delimiter $$

create trigger trigger_after_delete_like
after delete on likes
for each row
begin
	update posts
	set like_count = if(like_count > 0, like_count - 1, 0)
	where post_id = old.post_id;
end $$

delimiter ;

-- bài 4: gửi lời mời kết bạn
delimiter $$

create procedure sp_send_friend_request(
	p_sender_id int,
    p_receiver_id int
)
begin
	declare count_check int;

	if p_sender_id = p_receiver_id then
		signal sqlstate '45000'
        set message_text = 'không thể tự gửi lời mời kết bạn';
	end if;

	select count(*) into count_check
	from friends
	where user_id = p_sender_id
	  and friend_id = p_receiver_id;

	if count_check > 0 then
		signal sqlstate '45000'
        set message_text = 'lời mời đã tồn tại';
	end if;

	insert into friends(user_id, friend_id)
	values(p_sender_id, p_receiver_id);
end $$

delimiter ;

delimiter $$

create trigger trigger_after_insert_friend
after insert on friends
for each row
begin
	insert into friend_logs(sender_id, receiver_id, action)
	values(new.user_id, new.friend_id, 'gửi lời mời kết bạn');
end $$

delimiter ;

-- bài 5: chấp nhận lời mời kết bạn
delimiter $$

create procedure sp_accept_friend_request(
	p_sender_id int,
    p_receiver_id int
)
begin
	declare count_check int;

	select count(*) into count_check
	from friends
	where user_id = p_sender_id
	  and friend_id = p_receiver_id
	  and status = 'pending';

	if count_check = 0 then
		signal sqlstate '45000'
        set message_text = 'không tồn tại lời mời hợp lệ';
	end if;

	update friends
	set status = 'accepted'
	where user_id = p_sender_id
	  and friend_id = p_receiver_id;

	insert into friends(user_id, friend_id, status)
	values(p_receiver_id, p_sender_id, 'accepted');
end $$

delimiter ;

-- bài 6: hủy kết bạn (transaction)
delimiter $$

create procedure sp_unfriend(
	p_user_id int,
    p_friend_id int
)
begin
	declare count_check int;

	start transaction;

	select count(*) into count_check
	from friends
	where user_id = p_user_id
	  and friend_id = p_friend_id
	  and status = 'accepted';

	if count_check = 0 then
		rollback;
		signal sqlstate '45000'
        set message_text = 'không tồn tại quan hệ bạn bè';
	end if;

	delete from friends
	where (user_id = p_user_id and friend_id = p_friend_id)
	   or (user_id = p_friend_id and friend_id = p_user_id);

	commit;
end $$

delimiter ;

-- bài 7: xóa bài viết
delimiter $$

create procedure sp_delete_post(
	p_post_id int,
    p_user_id int
)
begin
	declare count_check int;

	start transaction;

	select count(*) into count_check
	from posts
	where post_id = p_post_id
	  and user_id = p_user_id;

	if count_check = 0 then
		rollback;
		signal sqlstate '45000'
        set message_text = 'không có quyền xóa bài viết';
	end if;

	delete from posts
	where post_id = p_post_id;

	commit;
end $$

delimiter ;

-- bài 8: xóa tài khoản người dùng
delimiter $$

create procedure sp_delete_user(
	p_user_id int
)
begin
	declare count_check int;

	start transaction;

	select count(*) into count_check
	from users
	where user_id = p_user_id;

	if count_check = 0 then
		rollback;
		signal sqlstate '45000'
        set message_text = 'user không tồn tại';
	end if;

	delete from users
	where user_id = p_user_id;

	commit;
end $$

delimiter ;
