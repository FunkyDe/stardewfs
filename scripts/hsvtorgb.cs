
using System;
using System.Collections.Generic;

namespace hsvtorgb
{
    class Color
    {
        private void convert(double hue, double saturation, double value)
        {
            double H = hue;
            while (H < 0.0)
            {
                H += 1.0;
                if (H < -1000000.0)
                {
                    H = 0.0;
                }
            }
            while (H >= 360.0)
            {
                H -= 1.0;
            }
            double R;
            double G;
            double B;
            if (value <= 0.0)
            {
                R = (G = (B = 0.0));
            }
            else if (saturation <= 0.0)
            {
                R = (G = (B = value));
            }
            else
            {
                double num = H / 60.0;
                int i = (int)Math.Floor(num);
                double f = num - (double)i;
                double pv = value * (1.0 - saturation);
                double qv = value * (1.0 - saturation * f);
                double tv = value * (1.0 - saturation * (1.0 - f));
                switch (i)
                {
                    case 0:
                        R = value;
                        G = tv;
                        B = pv;
                        break;
                    case 1:
                        R = qv;
                        G = value;
                        B = pv;
                        break;
                    case 2:
                        R = pv;
                        G = value;
                        B = tv;
                        break;
                    case 3:
                        R = pv;
                        G = qv;
                        B = value;
                        break;
                    case 4:
                        R = tv;
                        G = pv;
                        B = value;
                        break;
                    case 5:
                        R = value;
                        G = pv;
                        B = qv;
                        break;
                    case 6:
                        R = value;
                        G = tv;
                        B = pv;
                        break;
                    case -1:
                        R = value;
                        G = pv;
                        B = qv;
                        break;
                    default:
                        R = (G = (B = value));
                        break;
                }
            }
            this.red = (int)(R * 255.0);
            this.green = (int)(G * 255.0);
            this.blue = (int)(B * 255.0);
        }
        public int red, green, blue;
        public Color(int a, int b, int c, bool hsv = true)
            : base()
        {
            if(!hsv)
            {
                this.red = a;
                this.green = b;
                this.blue = c;
            }
            else
            {
                convert((double) a * 3.6, (double) b / 100.0, (double) c / 100.0);
            }
        }
        override public int GetHashCode()
        {
            return this.red * 65536 + this.green * 256 + this.blue;
        }
        public string toString()
        {
            return string.Format("{0},{1},{2}", this.red, this.green, this.blue);
        }
    }
    class HSVConvert
    {
        static void Main()
        {
            Dictionary<Color, Color> cmap = new Dictionary<Color, Color>();
            for(int h = 0; h < 100; h++)
            {
                for(int s = 0; s < 100; s++)
                {
                    for(int v = 0; v < 100; v++)
                    {
                        Color c = new Color(h, s, v);
                        Color key = new Color(h, s, v, false);
                        cmap[key] = c;
                    }
                }
            }
            Console.Error.WriteLine(cmap.Count);
            foreach(Color key in cmap.Keys)
            {
                Color c = cmap[key];
                Console.WriteLine(string.Format("{0},{1}", key.toString(), c.toString()));
            }
        }
    }
}
