<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>NASIFIXX — Build Your Identity</title>
    <meta name="description" content="NASIFIXX builds modern websites, business software and custom web applications.">
    <style>
        * {
            margin: 0;
            padding: 0;
            box-sizing: border-box;
        }

        body {
            background: #080808;
            color: #fff;
            font-family: Arial, Helvetica, sans-serif;
            line-height: 1.6;
        }

        .container {
            width: min(1120px, 90%);
            margin: auto;
        }

        header {
            border-bottom: 1px solid #222;
            padding: 22px 0;
        }

        nav {
            display: flex;
            align-items: center;
            justify-content: space-between;
        }

        .logo {
            font-size: 25px;
            font-weight: 900;
            letter-spacing: -1px;
        }

        .logo span {
            color: #CCFF06;
        }

        nav a {
            color: #ccc;
            text-decoration: none;
            margin-left: 25px;
            font-size: 14px;
        }

        nav a:hover {
            color: #CCFF06;
        }

        .hero {
            min-height: 620px;
            display: flex;
            align-items: center;
            padding: 90px 0;
        }

        .tag {
            display: inline-block;
            border: 1px solid #444;
            color: #CCFF06;
            border-radius: 30px;
            padding: 7px 15px;
            font-size: 12px;
            margin-bottom: 25px;
        }

        h1 {
            font-size: clamp(44px, 7vw, 82px);
            line-height: 1.08;
            letter-spacing: -4px;
            max-width: 850px;
        }

        h1 span {
            color: #CCFF06;
        }

        .hero p {
            color: #aaa;
            font-size: 17px;
            max-width: 570px;
            margin: 25px 0 32px;
        }

        .btn {
            display: inline-block;
            background: #CCFF06;
            color: #080808;
            padding: 14px 25px;
            border-radius: 5px;
            text-decoration: none;
            font-weight: bold;
        }

        .btn:hover {
            background: #fff;
        }

        .services {
            padding: 75px 0;
            border-top: 1px solid #222;
        }

        .section-title {
            font-size: 36px;
            margin-bottom: 35px;
        }

        .cards {
            display: grid;
            grid-template-columns: repeat(3, 1fr);
            gap: 20px;
        }

        .card {
            padding: 30px;
            background: #111;
            border: 1px solid #252525;
            border-radius: 9px;
        }

        .card h3 {
            color: #CCFF06;
            margin-bottom: 12px;
        }

        .card p {
            color: #999;
            font-size: 14px;
        }

        footer {
            border-top: 1px solid #222;
            padding: 25px 0;
            color: #888;
            font-size: 13px;
        }

        @media(max-width: 700px) {
            nav {
                flex-direction: column;
                gap: 15px;
            }

            nav a {
                margin: 0 8px;
            }

            h1 {
                letter-spacing: -2px;
            }

            .cards {
                grid-template-columns: 1fr;
            }

            .hero {
                min-height: 500px;
            }
        }
    </style>
</head>
<body>

<header>
    <div class="container">
        <nav>
            <div class="logo">NASI<span>FIXX</span></div>
            <div>
                <a href="/">Home</a>
                <a href="#services">Services</a>
                <a href="mailto:nasifixx@gmail.com">Contact</a>
            </div>
        </nav>
    </div>
</header>

<main>
    <section class="hero container">
        <div>
            <span class="tag">WELCOME TO NASIFIXX</span>
            <h1>Build Your <span>Identity.</span><br>Build Your Future.</h1>
            <p>
                We create modern websites, powerful business software
                and custom digital solutions to help your business grow.
            </p>
            <a class="btn" href="mailto:nasifixx@gmail.com">Let's Work Together ↗</a>
        </div>
    </section>

    <section class="services" id="services">
        <div class="container">
            <h2 class="section-title">What We Do.</h2>
            <div class="cards">
                <div class="card">
                    <h3>Website Development</h3>
                    <p>Modern, responsive and professional websites for your brand.</p>
                </div>
                <div class="card">
                    <h3>Business Software</h3>
                    <p>Smart software solutions to manage and grow your business.</p>
                </div>
                <div class="card">
                    <h3>Custom Web Application</h3>
                    <p>Powerful custom dashboards and web applications built for you.</p>
                </div>
            </div>
        </div>
    </section>
</main>

<footer>
    <div class="container">
        © {{ date('Y') }} NASIFIXX. All Rights Reserved. | Build Your Identity.
    </div>
</footer>

</body>
</html>
